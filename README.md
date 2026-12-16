# make-team — retired

**Retired on 2026-12-16.** make-team is no longer maintained: do not install it or start new campaigns with it.
- For one session that scales up with subagents under `/goal`, use [`/make-goal`](https://github.com/carbonscott/make-goal).
- For a team of sandboxed agents run by a boss, use [`/tmux-agent-team`](https://github.com/carbonscott/tmux-agent-team), which now plans a run through make-goal's interview pages.

Its one distinctive part, a boss forced into the `/goal` loop, was dropped: tmux-agent-team's boss follows the runbook, bounded by the run's time budget. The rest of this page describes make-team as it was, for the record.

---

## What make-team was

A [Claude Code](https://claude.com/claude-code) skill that turns a rough goal into a **campaign for a tmux agent team**: a contract for Claude Code's `/goal` loop in which the looping agent is the *boss* of a team, and the team does the work.

It joins two things:

- [`make-goal`](https://github.com/carbonscott/make-goal)'s contract, ledger and claims file, which keep a long run honest and reviewable;
- [`tmux-agent-team`](https://github.com/carbonscott/tmux-agent-team)'s lead and helpers, each a sandboxed Claude Code session whose work counts only when a merge job's check accepts it.

```
you ── /make-team (interview, contract, your approval)
         └─ "launch" → tmux session boss-<slug>: Claude Code under /goal, the boss
              └─ builds and launches → tmux session team-<slug>: lead + helpers
```

The boss writes work lists and their checks, starts the team, supervises it and verifies what lands. It never does the work. Each iteration it decides whether to give the same team more work (`extend`) or to start a new team on the same repository and board (`relaunch`).

Because the boss writes the checks its team is judged by, one check stays out of its hands: the **final check**, a single command you approve during the interview. The team harness fixes it at setup, with the files it relies on, and neither the agents nor the boss can change it afterwards.

## What it produces

From a rough goal, the skill writes five files into `.team/` in your working directory (four if you decline the claims file):

| File | What it is |
|---|---|
| `.team/<slug>.json` | The contract: `done_when` (the final check first), the boss's operating mode, guardrails, and the bound |
| `.team/<slug>.team.json` | The team: source repository and commit, final check, agents, model, profile, time budget, stall limit |
| `.team/<slug>.boss.md` | The boss's playbook: set up, wait, handle a stall or a pause, extend or relaunch, finish |
| `.team/<slug>.ledger.json` | One entry per iteration: the decision, the work list, what landed |
| `.team/<slug>.claims.json` | The campaign's key claims, each tagged `verified`, `inherited` or `inferred` |

Then it prints the command that starts the loop:

```
/goal work until all done_when conditions are met, or its bound is reached (the team's clock prints TIME UP, or the campaign is stopped on a real violation), in @.team/<slug>.json
```

Or say **launch** and the skill starts the boss for you with [`scripts/launch-boss.sh`](scripts/launch-boss.sh): a fresh Claude Code session in tmux session `boss-<slug>`, in permission mode `auto`, with Remote Control on. The boss builds the team's work directory in `.team/<slug>.work` and launches the team in `team-<slug>`. The script never answers Claude Code's folder-trust prompt.

## How a campaign ends

| Ending | What you get |
|---|---|
| The final check passes | The result as a new local branch `team/<slug>` in your repository (nothing is pushed), a page `.team/<slug>.report.html`, and the run sealed in one archive file in `.team/` |
| The time budget runs out | A gap report of every unmet `done_when` item; the work directory is left as it is |
| The monitor catches a real violation | The boss ends the team and stops; the blocked action is printed for you |

There is no iteration ceiling. The bound is the team's running-time budget (240 minutes unless you change it); pauses and time down do not count against it.

## Requirements

- Claude Code with `/goal` and permission mode `auto`.
- The `tmux-agent-team` skill, in a version that has `harness/boss.sh extend` and `./launch.sh --relaunch`, and what it needs: Linux, `tmux`, `git`, `uv`, `bwrap`.

## Install

```bash
git clone https://github.com/carbonscott/tmux-agent-team ~/.claude/skills/tmux-agent-team
git clone <this repository> ~/.claude/skills/make-team
```

## Usage

Inside Claude Code, in the repository the team should work on:

```
/make-team <rough goal, and the one command that proves the whole thing done>
```

The skill asks only for what is missing: whether the goal ends in something a command can check, the repository and commit to start from, the final check and the files it relies on, any other end states, and guardrails. It then shows the contract and a Team block for you to confirm or change, role-plays the `/goal` evaluator on made-up outputs to confirm the condition can be judged from text, and waits for your approval before writing anything.

A goal that ends in a finding or a decision, not in a state a command can check, is a better fit for `/make-goal`.

## Defaults

| Setting | Default |
|---|---|
| Team | `lead` plus 3 helpers |
| Model, effort | Claude Code's default model, `medium` |
| Profile | `sealed` (shell and file tools, no network) |
| Time budget | 240 minutes of team running time |
| Stall limit | 30 minutes without an accepted merge |
| Iteration floor | 1 |
| Boss permission mode | `auto` |

## Tests

`bash tests/test_launch.sh` checks the launcher with stand-in `tmux` and `claude` programs. It starts no session.
