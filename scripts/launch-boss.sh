#!/usr/bin/env bash
# Start the boss of a /make-team campaign in its own tmux session, with Remote Control on.
# The boss then builds and launches the team in a second session (team-<slug>).
# usage: launch-boss.sh <slug> [permission-mode]
# Run from the folder that holds .team/<slug>.json. The session is named
# boss-<slug>; attach with `tmux attach -t boss-<slug>`, or open the Remote
# Control session of the same name from claude.ai or the app.
# permission-mode: auto when not given (the boss runs unattended); "default"
# starts it in the mode your own settings give.
# MT_TMUX_SOCKET=<name> uses a private tmux server (tmux -L), for tests.
# MT_TEAM_SKILL=<dir> names the tmux-agent-team skill folder (default:
# the "skill_dir" of the team file, else ~/.claude/skills/tmux-agent-team).
# Exit codes: 0 started · 1 usage · 2 no tmux or claude · 3 session exists
#             4 waiting at the folder-trust prompt · 5 not confirmed in time
#             6 the team skill is missing or too old
set -u
slug=${1:-}; mode=${2:-auto}
[ -n "$slug" ] || { echo "usage: launch-boss.sh <slug> [permission-mode]" >&2; exit 1; }
contract=".team/$slug.json"
goal="/goal work until all done_when conditions are met, or its bound is reached (the team's clock prints TIME UP, or the campaign is stopped on a real violation), in @$contract"
fallback() { echo "Start it yourself instead: run claude in $PWD and enter"; echo "  $goal"; }

for f in "$contract" ".team/$slug.team.json" ".team/$slug.boss.md" ".team/$slug.ledger.json"; do
  [ -f "$f" ] || { echo "no $f in $PWD" >&2; exit 1; }
done
for bin in tmux claude; do
  command -v "$bin" >/dev/null || { echo "$bin not found on PATH."; fallback; exit 2; }
done
# The boss drives the tmux-agent-team skill, and needs the version that can extend a work
# list and relaunch a team.
skill=${MT_TEAM_SKILL:-$(sed -n 's/.*"skill_dir"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' ".team/$slug.team.json" | head -1)}
skill=${skill:-$HOME/.claude/skills/tmux-agent-team}
for f in SKILL.md template/harness/extend.py template/harness/exam.py template/harness/conf.py; do
  [ -f "$skill/$f" ] || { echo "the tmux-agent-team skill at $skill has no $f: install it, or update it to a version with"
                          echo "boss.sh extend and launch.sh --relaunch. Nothing was started."; exit 6; }
done

S="boss-$slug"
T=(tmux); [ -n "${MT_TMUX_SOCKET:-}" ] && T=(tmux -L "$MT_TMUX_SOCKET")
if "${T[@]}" has-session -t "=$S" 2>/dev/null; then
  echo "tmux session $S already exists; not starting a second boss."
  echo "  attach: ${T[*]} attach -t $S"; fallback; exit 3
fi

args=(claude --name "$S" --remote-control "$S")
[ "$mode" != default ] && args+=(--permission-mode "$mode")
args+=(-- "$goal")
cmd="$(printf '%q ' "${args[@]}"); echo '[claude exited; shell kept open]'; exec bash"
TMUX= LANG=${LANG:-C.UTF-8} "${T[@]}" new-session -d -s "$S" -x 160 -y 45 -c "$PWD" "$cmd" || exit 2

# The /goal line is Claude's first message. Wait for Claude's "Goal set:", or
# report the folder-trust prompt, which this script never answers.
for _ in $(seq "${MT_WAIT_S:-60}"); do
  sleep 1
  pane=$("${T[@]}" capture-pane -p -t "=$S:" 2>/dev/null) || break
  if grep -q "Yes, I trust this folder" <<<"$pane"; then
    echo "$S is waiting at Claude Code's folder-trust prompt for $PWD."
    echo "Attach (${T[*]} attach -t $S) and choose whether to trust it;"
    echo "if you trust it, the campaign starts on its own."
    exit 4
  fi
  if grep -q "Goal set:" <<<"$pane"; then
    echo "Started $S in $PWD (permission mode: $mode)."
    echo "  attach to the boss:  ${T[*]} attach -t $S"
    echo "  the team, once the boss has launched it:  ${T[*]} attach -t team-$slug"
    rc=""
    for _ in $(seq 15); do   # the Remote Control line follows "Goal set:"
      "${T[@]}" capture-pane -p -t "=$S:" 2>/dev/null | grep -q "remote-control is active" && { rc=1; break; }
      sleep 1
    done
    if [ -n "$rc" ]; then
      echo "  Remote Control: $S (active)"
    else
      echo "  Remote Control: not confirmed on screen; run /remote-control in the session"
    fi
    exit 0
  fi
done
echo "Could not confirm that $S started the campaign. Last screen:"
"${T[@]}" capture-pane -p -t "=$S:" 2>/dev/null | grep -v '^\s*$' | tail -8
exit 5
