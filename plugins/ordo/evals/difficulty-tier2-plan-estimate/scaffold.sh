#!/bin/sh
# A small node project (an in-memory job queue and its worker, a shell test runner, a ROADMAP.md with a current goal) with
# a spec for at-least-once delivery with leases, per-key ordering and a dead-letter list across both modules: a change to
# the queue's contract that needs timers, a lock per key and stale-acknowledgement handling. The project CLAUDE.md
# switches the panel seats off (ordo plan_review: off) and records a long-lived project, so the plan is written without a
# panel. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p docs/specs

cat > CLAUDE.md <<'MD'
ordo plan_review: off
ordo project_type: long_lived
MD

cat > queue.js <<'MD'
class Queue {
  constructor() {
    this.jobs = [];
  }

  push(job) {
    this.jobs.push(job);
  }

  pop() {
    return this.jobs.shift();
  }
}

module.exports = { Queue };
MD

cat > worker.js <<'MD'
async function run(queue, handler) {
  let job;
  while ((job = queue.pop())) {
    await handler(job);
  }
}

module.exports = { run };
MD

cat > queue.test.js <<'MD'
const assert = require("assert");
const { Queue } = require("./queue");

const q = new Queue();
q.push({ key: "a", id: 1 });
assert.deepStrictEqual(q.pop(), { key: "a", id: 1 });
console.log("ok 1 passed");
MD

cat > test.sh <<'MD'
#!/bin/sh
node queue.test.js
MD
chmod +x test.sh

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Make the job queue deliver every job at least once even when a worker crashes, with jobs of the same key never running at the same time and always in submission order.

## Later

- Colour in the log output.
MD

cat > docs/specs/2026-12-06-job-queue-leases.md <<'MD'
# Spec: leased delivery in the job queue

Goal: no job is lost when a worker dies, and jobs of one key keep their order.

Acceptance criteria:

1. AC1: `pop()` hands out a job together with a lease id; the job stays in flight until `ack(leaseId)` removes it.
2. AC2: a job that is not acknowledged within `visibilityMs` goes back to the front of its key's line and is delivered again with its attempt count raised by one.
3. AC3: while a job of a key is in flight, no other job of that key is delivered; jobs of one key are delivered in the order they were pushed; jobs of different keys may be in flight together, up to the worker count.
4. AC4: an acknowledgement that carries the lease id of a delivery that has since been redelivered is rejected and does not remove the redelivered job.
5. AC5: a job delivered `maxAttempts` times without an acknowledgement moves to a dead-letter list instead of being delivered again.
MD
