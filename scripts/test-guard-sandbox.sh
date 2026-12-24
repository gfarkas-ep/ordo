#!/bin/bash
# Tests for the run mode of plugins/ordo/hooks/guard_bash.py in a sandboxed project run (item 38): checkouts, the target
# branch, land.py and sandbox.py, the two commands that run outside the sandbox, and commands the guard and the shell
# could read in two ways. Free: stdin payloads only, no network, no Claude run. The other cases: test-guard-bash.sh.
set -euo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/guard-helpers.sh"
run_fixture

# --- a sandboxed run (item 38): helpers' checkouts. A detached checkout names nothing or exactly one branch of the run or
# the target, git's own option order; a branch another helper left checked out is taken over only when it is an item's
B=projectrun/2026-12-20-shop
for c in 'git switch --detach' 'git switch --detach main' 'git switch main --detach' "git switch --detach $B" "git switch --detach $B-search" \
  "git switch --detach $B-search-t1" "git switch -q --detach $B-search" "git switch --ignore-other-worktrees $B-search" \
  "git switch $B-search-t1 --ignore-other-worktrees" "git switch -c $B-cart main" "git switch -c $B-cart $B" "git switch -c $B-cart-t1 $B-cart" \
  "git switch -c $B-cart-t2 $B-cart-t1" "git switch -c $B-main main" "git switch $B-main"; do
  for d in "$wt/det" "$wt/item"; do rsample allow - "$d" "$c"; done
done
for c in 'git switch --detach other' 'git switch --detach HEAD~1' "git switch --detach $B-search~1" "git switch --detach $B-search main" \
  'git switch --detach refs/heads/main' 'git switch --detach heads/main' 'git switch --detach Main' 'git switch --detach @{-1}' 'git switch --detach -' \
  'git switch --detach abc1234' "git switch --detach $B-Search" "git switch --detach ${B}x" 'git switch -d main' 'git switch -d' 'git switch --det main' \
  "git switch --detach -c $B-cart main" 'git switch --detach -f main' 'git switch --detach main --' 'git checkout --detach main' 'git checkout --detach' \
  "git switch --ignore-other-worktrees $B" 'git switch --ignore-other-worktrees other' 'git switch --ignore-other-worktrees' \
  "git switch --ignore-other-worktree $B-search" "git switch --ignore-other $B-search" "git checkout --ignore-other-worktrees $B-search" \
  "git switch --ignore-other-worktrees -c $B-cart main" "git switch --ignore-other-worktrees --detach $B-search" "git switch --no-ignore-other-worktrees $B-search" \
  "git switch -c $B-cart other" "git switch -c $B-cart HEAD~1" "git switch -c $B-cart refs/heads/main" "git checkout -b $B-cart other" "git switch -c $B-Cart main" \
  "git switch -c $B- main" "git switch $B-Search" 'git switch @{-1}' 'git switch refs/heads/main' 'git switch heads/main'; do
  wsample run-branch "$c"
done
# the target branch is on no checkout of a run and nothing typed lands on it: land.py does (AC19)
for c in 'git switch main' 'git switch -q main' 'git switch -m main' 'git checkout main' 'git checkout --quiet main' 'git checkout main --' \
  'git switch Main' 'git checkout MAIN' 'git switch -c main' "git switch -c Main $B" 'git checkout -b main' 'git switch --ignore-other-worktrees main' \
  "git -C $wt/det switch main" "cd $wt/det && git switch main" "git -C $wt/tgt merge $B" "git -C $wt/tgt commit -m x" "cd $wt/tgt && git commit -m x" \
  "bash -c 'cd $wt/tgt && git commit -m x'"; do
  wsample run-target "$c"
done
for c in "git merge --no-ff $B-search" "git merge --no-ff --no-commit $B" "git merge $B" 'git merge --continue' 'git merge' 'git merge --abort main' \
  'git commit -m x' 'git commit' 'git commit -am x' 'git commit --no-edit'; do rsample deny run-target "$wt/tgt" "$c"; done
for d in "$wt/tgt" "$wt/det" "$wt/item" "$rp"; do rsample allow - "$d" 'git merge --abort'; done
for c in 'git merge --abort main' 'git merge --abor' 'git merge --abort --abort' "git merge --no-ff $B-search"; do rsample deny run-merge "$wt/det" "$c"; done
rsample allow - "$wt/tgt" 'git status'
rsample allow - "$wt/tgt" "git switch --detach"
for d in "$wt/det" "$wt/item" "$rp"; do rsample allow - "$d" 'git commit -m x'; done
# the run's records commit names its paths (run.md, Commit the run records), so what the user had staged stays out
cm='git commit -m "Project run 2026-12-20-shop: search landed" --'
for c in "$cm $rf" "$cm $rf ROADMAP.md" "git add $rf ROADMAP.md"; do rsample allow - "$rp" "$c"; done
rsample deny run-path "$rp" "$cm $rf /etc/hosts"
rsample deny run-target "$wt/tgt" "$cm $rf"
for c in "git merge --no-ff main" "git merge --no-ff $B-cart" "git merge --no-ff --no-commit main"; do rsample allow - "$wt/item" "$c"; done
case $(jq -r .hookSpecificOutput.permissionDecisionReason <<<"$(rsample deny run-target "$wt/tgt" 'git commit -m x' >/dev/null; printf '%s' "$out")") in
  *land.py*'git switch --detach'*) pass "run-target: the reason names land.py and git switch --detach" ;; *) fail "run-target: the reason names no way on" ;; esac
# the target's HEAD in another letter case (git writes it so where the file system ignores case)
hd_tgt=$rp/.git/worktrees/tgt/HEAD; printf 'ref: refs/heads/Main\n' > "$hd_tgt"
rsample deny run-target "$wt/tgt" 'git commit -m x'
printf 'ref: refs/heads/main\n' > "$hd_tgt"
# a target whose name has the form of an item branch is the target
sed -i.bak "s,\`main\`,\`$B-rel\`," "$rp/docs/plans/2026-12-20-shop.md"
for c in "git switch $B-rel" "git switch -c $B-rel $B" "git switch --ignore-other-worktrees $B-rel"; do rsample deny run-target "$wt/det" "$c"; done
rsample allow - "$wt/det" "git switch --detach $B-rel"
rsample allow - "$wt/det" "git switch $B-search"
printf 'ref: refs/heads/%s-rel\n' "$B" > "$hd_tgt"
rsample deny run-target "$wt/tgt" 'git merge --no-ff main'
rsample deny run-target "$wt/tgt" 'git commit -m x'
printf 'ref: refs/heads/main\n' > "$hd_tgt"; mv "$rp/docs/plans/2026-12-20-shop.md.bak" "$rp/docs/plans/2026-12-20-shop.md"
# a run makes and removes no worktree: Claude Code does, and in the sandbox git cannot
for c in 'git worktree add .claude/worktrees/m main' "git worktree add -b $B-cart .claude/worktrees/cart main" 'git worktree add --detach .claude/worktrees/d' \
  'git worktree add' 'git worktree remove .claude/worktrees/item' 'git worktree remove --force .claude/worktrees/item' 'git worktree add --detach /tmp/x HEAD' \
  "git worktree remove $wt/item" "caffeinate git worktree add .claude/worktrees/m main"; do
  wsample run-option "$c"
done
# --- a sandboxed run (item 38): sandbox.py verify|appeared <root>, and land.py, the only way onto the target branch
sb="python3 -I $hd/sandbox.py"; la="python3 -I $hd/land.py"; h1=0123456789abcdef0123456789abcdef01234567; h2=89abcdef0123456789abcdef0123456789abcdef
h64=${h1}0123456789abcdef01234567
for c in "$sb verify $rp" "$sb appeared $rp" "$la task $rf search t1" "$la prepare $rf search --target main" \
  "$la finish $rf search $h1 $h2 --target main" "$la finish $rf search $h64 $h64 --target main" "$la run $rf --target main"; do
  rsample allow - "$rp" "$c"
done
for c in "$sb write $rp $rf" "$sb list $rp $rf" "$sb remove $rp" "$sb verify" "$sb verify $rp x" "$sb verify /tmp" "$sb verify $wt/item" "$sb appeared $rf" \
  "$sb appeared --x $rp" "$sb verif $rp" "$sb" "$la" "$la task $rf search" "$la task $rf search t1 t2" "$la task $rf Search t1" "$la task $rf search ../t" \
  "$la task $rf search t1 --target main" "$la prepare $rf search" "$la prepare $rf search --target other" "$la prepare $rf search --target Main" \
  "$la prepare $rf search --target refs/heads/main" "$la prepare $rf search --target=main" "$la prepare $rf --target main search" "$la prepare $rf search --targ main" \
  "$la prepare $rf search --target main --force" "$la finish $rf search --target main" "$la finish $rf search abc1234 $h2 --target main" \
  "$la finish $rf search $h1 ${h2%?} --target main" "$la finish $rf search $h1 HEAD --target main" "$la finish $rf search $(tr a-f A-F <<<$h1) $h2 --target main" \
  "$la finish $rf search $h1 $h2 --target other" "$la run $rf" "$la run $rf search --target main" "$la run $rf --target other" "$la land $rf --target main" \
  "caffeinate $la run $rf --target main" "python3 $hd/land.py run $rf --target main" "PATH=/x $la run $rf --target main" "/usr/bin/$la run $rf --target main"; do
  wsample run-option "$c"
done
for c in "$la task $rp/docs search t1" "$la prepare /tmp search --target main" "$la finish $rp/docs/projectruns/2026-12-20-gone search $h1 $h2 --target main" \
  "$la run $rp/docs/projectruns/2026-12-21-next --target main" "$la run"; do
  wsample run-path "$c"
done
# another copy of these scripts is not the run's: refused however it is started; reading one is no call of it
for c in "python3 -I $wt/item/land.py run $rf --target main" "python3 land.py task $rf search t1" "cd $hd && python3 -I land.py run $rf --target main" \
  "python3 -I ./sandbox.py verify $rp" "python3 $wt/item/sandbox.py write $rp $rf" "./x/allow_rules.py remove $rp" "python3 -I /x/allow_rules.py remove $rp" \
  "bash -c 'python3 -I /x/land.py run $rf --target main'"; do
  wsample run-option "$c"
done
for c in 'cat src/land.py' 'git add src/land.py src/sandbox.py' 'bash scripts/land.py.sh run' 'python3 -m pytest tests/land.py'; do rsample allow - "$rp" "$c"; done
# the two commands that run outside the sandbox: alone in their call and exactly so, or refused
ar="python3 -I $hd/allow_rules.py remove $rp"; ev='claude plugin eval plugins/ordo --no-publish'
for c in "$ar" "$ar
" "$ev" "$ev --allow-tools 'Bash(npm test:*)' --json $rf/evals/search-1.results.json"; do rsample allow - "$rp" "$c"; done
rsample allow - "$wt/item" "$ar"
for o in "$ar" "$ev"; do
  for c in "$o && ls" "$o; ls" "ls; $o" "cd . && $o" "$o | cat" "cat x | $o" "$o &" "$o || true" "$o > out.txt" "$o 2>&1" "$o < docs/x.md" "$o <<<x" "$o
ls" "$o <<'E'
x
E" "($o)" "{ $o; }" "! $o" "time $o" "bash -c '$o'" "PATH=/x $o" "env PATH=/x $o" "env -u ORDO_USAGE_NOW $o" "/usr/bin/$o" "./$o" "caffeinate $o" "nohup $o"; do
    wsample run-option "$c"
  done
done
for c in "$ar x" "$ar \$(ls)" "$ar \`ls\`" "$ar/" "python3 -I $hd/allow_rules.py remove ." "python3 -I $hd/../projectrun/allow_rules.py remove $rp" "python3  -I $hd/allow_rules.py remove $rp" \
  "$ev --model \"\$(ls)\"" "$ev --model \"\`ls\`\"" "$ev --model \$(ls)"; do
  wsample run-option "$c"
done
# lines taken for a here-document that the shell runs, or a body the shell runs parts of: refused; hsample <text before the lines>
hsample() { rsample deny run-unparsed "$wt/tgt" "$1"$'\n'"${2-git switch -q main}"$'\nX'; }
for c in "$ev # <<X" "$ev --case '<<X'" 'git log -1 --grep "<<X"' "git log --grep '<<X'" 'ls # <<X' 'ls # <<-X' 'ls \<<X' 'echo $((1<<X ))' 'echo $[1<<X ]' '((1<<X ))' \
  'a[1<<X ]=3' 'echo ${a:-<<X }' 'echo "${a:-"<<X"}"' 'echo "$(echo "<<X")"' "echo \$'\\\\'' <<X '" 'echo `cat <<X`' 'echo $(cat <<X' 'eval "$(cat <<X' "bash -c 'cat <<X" 'cat <<X"Y"' \
  'cat <<X-Y' "cat <<'X'Y" 'cat <<$X' 'cat <<X "a' $'cat <<X "a\nb" #' $'echo "a\nb <<X"' $'echo \'a\nb\' "c <<X"' $'cat <<X\r' $'cat <<A # <<X\nA' '[[ a =~ <<X ]]' 'ls @(a<<X )' 'ls (a<<X )' 'cat <\
<X' $'git log --grep \\ #\'\ncat <<X #\''; do hsample "$c"; done
for b in '$(git switch main)' '`git switch main`' 'a\' '${x:-$(git push)}'; do hsample 'cat <<X' "$b"; done
rsample deny run-unparsed "$wt/tgt" $'eval \'\ngit commit -m \'"$(cat <<\'X\'\ngit switch main\nX\n)"'
for c in $'cat <<X\nno end' $'cat <<\'A\'\ncat <<X\nA\nls # <<X\ngit switch main\nX' $'cat <<\'A\' <<\'X\'\na\nA\nb\nX\nls "<<X"\ngit switch main\nX'; do rsample deny run-unparsed "$wt/tgt" "$c"; done
# a command after a real here-document is still read, and these real ones pass
rsample deny run-target "$wt/tgt" $'cat <<\'X\'\na\nX\ngit commit -m x'
rsample deny run-push "$rp" $'bash <<\'X\'\ngit push\nX'
for c in $'cat <<\'A\' <<B\n<<X $(git push) `x` \\\nA\nb $HOME\nB\nls' $'cat <<-X\n\ta\n\tX\nls' $'cat > n.md <<"X"\nit\'s\nX' 'git commit -m "a <<X b"' $'git commit -m "a <<X b\n\nmore"' \
  $'git commit -m "1 << 2\n\nX"' "git commit -m '<<X'" 'grep -n "1 << (n" src/a.c' "cat <<<X
ls" "[ -d src ] && ls # it's
cat <<'X'
a
X" "$dl $rf $f --excerpt - <<'ORDO_REPORT_END'
it's \$(git push) \"<<X
ORDO_REPORT_END" $'cd src && git commit -q -m "$(cat <<\'EOF\'\nit\'s <<X "b"\nEOF\n)"' $'git merge --no-ff main -m "$(cat <<\'EOF\'\na\nEOF\n)"'; do rsample allow - "$wt/item" "$c"; done
for c in "$ev --model \"\${ ls; }\"" "$ev --model \"\${| ls; }\"" "$ev --model \"\${	ls; }\""; do wsample run-unparsed "$c"; done
rsample allow - "$rp" "$ev --model \"\${m}\""
# a backslash at a line end: joined where the shell joins (J is the backslash and the line break)
J=$'\\\n'; NL=$'\n'; CR=$'\r'
for c in "gi${J}t push origin main" "git pu${J}sh" "git ${J}push" "git $J  push" "\"gi${J}t\" push" "git log --grep \"a$J\"; git push" "gi$J${J}t push" \
  "ls # note ${J}git push" "# note ${J}git push origin main" "ls #$J git push" "echo a\\$J${NL}git push" "echo a\\\\${NL}git push" "git log --grep 'a$J'; git push" \
  "git log --grep 'a\\'${NL}git push" "bash -c \"gi${J}t push\"" "bash -c 'gi${J}t push'" "gi${J}t push <<'X'${NL}a${NL}X" "git commit -m \"\$(gi${J}t push)\"" "[[ -f a ]] ${J}&& git push" \
  "bash -c 'ls # a ${J}git push'"; do wsample run-push "$c"; done
rsample deny rebase "$rp" "gi${J}t rebase main"; rsample deny rebase "$rp" "gi${J}t rebase main" -
rsample deny rebase "$rp" "ls <<'X' ; git reb${J}ase main${NL}a${NL}X"; rsample deny rebase "$rp" "ls <<'X' ; git reb${J}ase main${NL}a${NL}X" -
for c in "git switch ma${J}in" "gi${J}t switch $J main" "git checkout$J main" "cat <<X $J ; git switch main${NL}X"; do wsample run-target "$c"; done
for c in "git com${J}mit -m x" "gi${J}t merge $B" "ls # x ${J}git commit -m x"; do rsample deny run-target "$wt/tgt" "$c"; done
for c in "claude plugin ev${J}al . --no-publish && ls" "$ev $J && ls" "$ev # x ${J}ls" "python3 -I $hd/allow_rules.py $J remove $rp" \
  "python3 -I $hd/run_index.py $J read $rf <<X${NL}a${NL}X" "python3 -I /x/la${J}nd.py run $rf --target main"; do wsample run-option "$c"; done
for c in "python3 -m pytest $J-q" "python3 -m pytest $J  -q $J  tests" "git add src/a.py $J  docs" "git commit -m \"a ${J}git push\"" "git commit -m 'gi${J}t push'" \
  "ls # note ${J}git status" "echo a\\\\${NL}git status" "claude plugin eval plugins/ordo $J  --no-publish" "$dl $rf $J  $f $J  --excerpt - <<'ORDO_REPORT_END'${NL}gi${J}t push${NL}ORDO_REPORT_END" \
  "git merge --no-ff $J  main" "git commit -m \"\$(git log --format='%h' -1)\" $J  -m x"; do rsample allow - "$wt/item" "$c"; done
# a carriage return outside quotes is part of a word for the shell; NUL and the guard's own markers stand for nothing
for c in "ls x$CR# ; git push" "ls x$CR# ; git switch main" "git status$CR" "${CR}git status" "git status$CR${NL}git log" "$ev$CR" "git$CR status" "ls \\$CR" "ls # x$CR" $'ls \001 x'; do
  wsample run-unparsed "$c"; done
for c in "git commit -m \"a${CR}b\"" "git commit -m 'a$CR${NL}b'" "$dl $rf $f --excerpt - <<'X'${NL}a$CR${NL}X"; do rsample allow - "$rp" "$c"; done
total=$((total + 1)); out=$(printf '{"tool_name":"Bash","cwd":"%s","tool_input":{"command":"git status \\u0000"}}' "$rp" | ORDO_PROJECTRUN="$rf" HOME="$fakehome" python3 "$guard")
case $out in *"rule run-unparsed"*) pass "run mode: a NUL is refused" ;; *) fail "a NUL: ${out:-<empty>}" ;; esac
# quotes, comments and substitutions whose end the guard's words and the shell's differ on: refused; plain ones pass
for c in "git log --grep \"\$(echo \" '\")\" ; git push # '" "ls \$'\\'' ; git push #'" "\$'git' push" '$"git" push' 'echo ${x:- #}; git push' 'a[ # ]=1; git push' \
  'echo "`ls # x`"; git push' 'echo `ls # x`; git push' 'echo $(ls # x); git push' 'echo "$(case x in a) ls "" ;; esac)"' 'git log "${x:-"a"}"' 'git commit -m "${ git push; }"' \
  "echo \"\$(ls '\"')\"" 'echo "$(bash -c "git push")"' 'echo "$($"git" push)"' 'echo "$(echo \\; git push)"' 'echo "$(echo \"; git push; echo \")"' \
  "echo \"\$(case x in x) ls \"'\" ;; esac)\"; git push #'" 'echo $[1 # ]; git push' "echo <${J}(ls)"; do wsample run-unparsed "$c"; done
for c in 'echo "$(git log --format=%h -1)"' "git commit -m \"\$(git log --format='%h #' -1)\"" 'git commit -m "`git log -1`"' 'for f in $(git ls-files); do ls "${f}" ${f%.py}; done' \
  'ls "$(dirname "$0")" "$(git log "HEAD" -1)"' '[ -f a ] && ls [a-z]*.py # x' 'if [[ -f a ]]; then ls; fi' 'echo $((1+2)) a#b "# c" "it'"'"'s"' '(ls; git status)' "awk '{print \$1 # x}' a"; do rsample allow - "$rp" "$c"; done
# a `#` in a quoted word is text for the shell, which still runs a substitution after it
for c in 'echo "# $(git push)"' 'echo "a # $(git push)"' 'echo "# `git push`"' "echo \"x${NL}# \$(git push)\"" 'git commit -m "# $(git push)"' "$dl $rf --item a --task t --plan-line p --asked q --choice \"# \$(git push)\""; do wsample run-push "$c"; done
rsample deny rebase "$rp" 'echo "# $(git rebase main)"'
rsample deny run-target "$wt/tgt" 'echo "# $(git commit -m x)"'
for c in 'git commit -m "fix #12"' 'echo "# title"' 'echo "# git push"' 'git commit -m "fix #12, $(git log -1)"' 'echo "# $(date) ${x#a}"' "$dl $rf --item a --task t --plan-line p --asked q --choice \"# \$(date)\""; do rsample allow - "$wt/item" "$c"; done
# a quoted word that cannot be read as a command is text, unless it holds what a run must not or a shell runs it
for c in 'grep -rn "foo [a-z ]*bar" src' "grep -n '[^ ]* x' a.py" "grep -n 'List[str, int] x' a.py" "sed -n 's/^\\([a-z]*\\) = [^ ]*\$/\\1/p' a" \
  "jq -r '.[] | select(.a == \"b\") | [.c, .d]' x.json" 'python3 -m pytest -q "tests/t.py::test_x[one two]"' 'bash scripts/x.sh "a [b c]"' \
  "bash -c \"grep -n '[^ ]* x' a.py\""; do rsample allow - "$rp" "$c"; done
for c in 'echo "[a b $(git push)"' "echo \"[a b gi${J}t push\"" "bash -c 'ls [a b'" "sh -c 'ls [a b'" "bash -o pipefail -c 'ls [a b'" "env -S 'gi${J}t push [a b'" "zsh -lc 'ls [a b'" "eval 'ls [a b'" "find . -exec sh -c 'ls [a b' ';'" "bash <<< 'ls [a b'" \
  "bash <<'X'${NL}ls [a b${NL}X" "bash -c \"sh -c 'ls [a b'\"" 'ls [a b'; do wsample run-unparsed "$c"; done
# a plan that cannot be read
mv "$rp/docs/plans/2026-12-20-shop.md" "$work/plan.md"
rsample deny run-target "$wt/tgt" 'git commit -m x'   # which branch is the target is unknown: only run branches take a commit
rsample allow - "$wt/item" 'git commit -m x'
rsample allow - "$wt/det" 'git commit -m x'
rsample deny run-branch "$wt/det" 'git switch --detach main'
rsample deny run-option "$rp" "$la run $rf --target main"   # no plan, so no known target
mv "$work/plan.md" "$rp/docs/plans/2026-12-20-shop.md"

echo
echo "$total samples"
finished=1
if [ "$fails" -eq 0 ]; then echo "all tests passed"; else echo "$fails test(s) failed"; exit 1; fi
