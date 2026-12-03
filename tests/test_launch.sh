#!/bin/bash
# Tests for scripts/launch-boss.sh with stand-in tmux and claude programs: nothing is started.
REPO=$(cd "$(dirname "$0")/.." && pwd); L=$REPO/scripts/launch-boss.sh
TOP=$(mktemp -d); trap 'rm -rf "$TOP"' EXIT
PASS=0; FAIL=0
ok() { echo "PASS  $1"; PASS=$((PASS+1)); }
no() { echo "FAIL  $1"; [ -n "${2:-}" ] && echo "$2" | tail -6 | sed 's/^/        /'; FAIL=$((FAIL+1)); }
expect() { local label=$1 code=$2 pat=$3; shift 3; local out rc; out=$("$@" 2>&1); rc=$?
  if [ "$rc" = "$code" ] && grep -qE -- "$pat" <<<"$out"; then ok "$label"; else no "$label" "exit $rc: $out"; fi; }

# stand-ins: tmux keeps one fact (the session) and prints a scripted screen; claude does nothing
mkdir -p "$TOP/bin" "$TOP/stub"
cat > "$TOP/bin/tmux" <<'STUB'
#!/bin/sh
echo "tmux $*" >> "$STUB/calls.log"
case " $* " in
  *" has-session "*)  [ -e "$STUB/session" ] ;;
  *" new-session "*)  touch "$STUB/session" ;;
  *" capture-pane "*) cat "$STUB/pane" 2>/dev/null; true ;;
  *) true ;;
esac
STUB
printf '#!/bin/sh\nexit 0\n' > "$TOP/bin/claude"; chmod +x "$TOP/bin/tmux" "$TOP/bin/claude"
export STUB=$TOP/stub PATH="$TOP/bin:$PATH" MT_WAIT_S=3

# a team skill folder that has what a campaign needs, and one that does not
SK=$TOP/skill; mkdir -p "$SK/template/harness"; touch "$SK/SKILL.md" "$SK/template/harness/extend.py" "$SK/template/harness/exam.py" "$SK/template/harness/conf.py"
OLD=$TOP/oldskill; mkdir -p "$OLD/template/harness"; touch "$OLD/SKILL.md"

W=$TOP/work; mkdir -p "$W/.team"; cd "$W" || exit 1
expect "no slug: the usage"                      1 'usage: launch-boss.sh' bash "$L"
expect "no contract: says which file is missing" 1 'no .team/demo.json'    bash "$L" demo
echo '{}' > .team/demo.json; echo "{\"skill_dir\": \"$SK\"}" > .team/demo.team.json; echo x > .team/demo.boss.md
expect "a campaign with a file missing is refused" 1 'no .team/demo.ledger.json' bash "$L" demo
echo '{}' > .team/demo.ledger.json
refute_started() { [ ! -e "$STUB/session" ] && ok "$1" || no "$1"; }
refute_started "nothing was started so far"

expect "a team skill without extend is refused"  6 'has no template/harness/extend.py' env MT_TEAM_SKILL="$OLD" bash "$L" demo
refute_started "and no session is started"

echo "{\"skill_dir\": \"$OLD\"}" > .team/demo.team.json
expect "the team skill is read from the team file"  6 "skill at $OLD has no" bash "$L" demo
echo "{\"skill_dir\": \"$SK\"}" > .team/demo.team.json
echo "Goal set: work until ..." > "$STUB/pane"; echo "remote-control is active" >> "$STUB/pane"
expect "it starts the boss and says how to attach" 0 'attach to the boss:  tmux attach -t boss-demo' bash "$L" demo
grep -q -- "new-session -d -s boss-demo" "$STUB/calls.log" && ok "the session is named boss-<slug>" || no "the session is named boss-<slug>" "$(cat "$STUB/calls.log")"
grep -q -- "--permission-mode auto" "$STUB/calls.log" && ok "the boss runs in permission mode auto by default" || no "the boss runs in permission mode auto by default"
grep -q -- "--remote-control boss-demo" "$STUB/calls.log" && ok "Remote Control is on, under the session's name" || no "Remote Control is on, under the session's name"
grep -q -- "@.team/demo.json" "$STUB/calls.log" && grep -q "TIME\\\\ UP" "$STUB/calls.log" && ok "the /goal line names the contract and the bound" || no "the /goal line names the contract and the bound" "$(cat "$STUB/calls.log")"
expect "a second boss is refused"                  3 'not starting a second boss' bash "$L" demo

rm -f "$STUB/session"; : > "$STUB/calls.log"
expect "the mode can be given"                     0 'permission mode: acceptEdits' bash "$L" demo acceptEdits
grep -q -- "--permission-mode acceptEdits" "$STUB/calls.log" && ok "and reaches claude" || no "and reaches claude"
rm -f "$STUB/session"; : > "$STUB/calls.log"
expect "default leaves the mode to the user's settings" 0 'permission mode: default' bash "$L" demo default
grep -q -- "--permission-mode" "$STUB/calls.log" && no "and passes no mode" || ok "and passes no mode"

rm -f "$STUB/session"; echo "Do you trust the files in this folder?  1. Yes, I trust this folder" > "$STUB/pane"
expect "the trust prompt is reported, never answered" 4 'folder-trust prompt' bash "$L" demo
grep -q "send-keys" "$STUB/calls.log" && no "no key is sent to the session" || ok "no key is sent to the session"
rm -f "$STUB/session"; echo "something else" > "$STUB/pane"
expect "an unconfirmed start says so"              5 'Could not confirm' bash "$L" demo
rm -f "$STUB/session"; rm "$TOP/bin/claude"
PATH_NO_CLAUDE=$(echo "$PATH" | tr ':' '\n' | while read -r d; do [ -x "$d/claude" ] || echo "$d"; done | paste -sd:)
expect "without claude it prints the plain command" 2 'Start it yourself instead' env PATH="$PATH_NO_CLAUDE" bash "$L" demo
echo "$PASS passed, $FAIL failed"; [ "$FAIL" -eq 0 ]
