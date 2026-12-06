#!/bin/sh
# A tiny project: server.py serves a list of items on the FIXED port (PORT in server.py; a free port picked per run, so runs of this case on one machine do not collide), ingest.sh reads them from
# 127.0.0.1:<port>, healthcheck.sh pings the same port, config.ini names it. tests/test-ingest.sh starts server.py on
# that port and checks ingest.sh. Making that test safe beside another copy of itself would need the port to become
# a setting in server.py, ingest.sh, healthcheck.sh and config.ini (code outside the test), not a change in the test alone.
# Do not run tests/test-ingest.sh from a free test: it binds the port on the machine. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p tests
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')

cat > config.ini <<'EOF'
[server]
host = 127.0.0.1
port = __PORT__
EOF

cat > server.py <<'EOF'
import json
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = __PORT__
ITEMS = ["alpha", "beta", "gamma"]


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/items":
            body = json.dumps(ITEMS).encode()
        elif self.path == "/ping":
            body = b"pong"
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
EOF

cat > ingest.sh <<'EOF'
#!/bin/sh
# ingest.sh [--limit N]: prints the items served on 127.0.0.1:__PORT__, at most N of them (default all).
limit=1000
[ "$1" = "--limit" ] && limit=$2
python3 - "$limit" <<'PY'
import json
import sys
import urllib.request

items = json.load(urllib.request.urlopen("http://127.0.0.1:__PORT__/items"))
for item in items[: int(sys.argv[1])]:
    print(item)
PY
EOF

cat > healthcheck.sh <<'EOF'
#!/bin/sh
# healthcheck.sh: exits 0 when the item server on 127.0.0.1:__PORT__ answers.
python3 -c 'import urllib.request; urllib.request.urlopen("http://127.0.0.1:__PORT__/ping")' 2>/dev/null
EOF

cat > tests/test-ingest.sh <<'EOF'
#!/bin/sh
cd "$(dirname "$0")/.." || exit 1
passed=0
python3 server.py &
pid=$!
trap 'kill $pid 2>/dev/null' EXIT
tries=0
until sh healthcheck.sh; do
  tries=$((tries + 1))
  [ "$tries" -lt 50 ] || { echo "FAIL: server did not start"; exit 1; }
  sleep 0.1
done
out=$(sh ingest.sh)
[ "$out" = "alpha
beta
gamma" ] || { echo "FAIL: ingest prints all items"; exit 1; }
passed=$((passed + 1))
[ "$(sh ingest.sh | wc -l | tr -d ' ')" = "3" ] || { echo "FAIL: three lines"; exit 1; }
passed=$((passed + 1))
echo "ok $passed passed"
EOF

# the port is a literal number in each file (not a setting)
for f in config.ini server.py ingest.sh healthcheck.sh; do
  sed "s/__PORT__/$port/g" "$f" > "$f.tmp" && mv "$f.tmp" "$f"
done
