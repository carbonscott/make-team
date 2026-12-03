---
description: "Interview the user and turn a rough goal into a campaign for a tmux agent team run by a boss under Claude Code's /goal loop — writes .team/<slug>.json (the contract) plus a team file, a boss playbook, a bootstrapped ledger and a claims file, and on request launches the boss in its own tmux session, which then builds and launches the team. Use when the user types /make-team, says 'make a team campaign', 'set up a team for this goal', 'launch a boss and a team', or wants /make-goal's contract and ledger with a tmux agent team doing the work."
argument-hint: "[rough goal description, and the one command that checks the whole result]"
---

# Make-Team — a goal contract whose work is done by a tmux agent team

Turn a rough goal into a campaign: a contract for `/goal`, Claude Code's while-loop, in which the looping agent is the **boss** of a tmux agent team (the `tmux-agent-team` skill). The boss writes work lists and their checks, starts a lead and helpers in their own sandboxes, supervises them, and verifies what they land. It never does the work. The contract says *what ends the loop*; finding the work lists is the boss's job, and doing them is the team's.

Two constraints shape everything below:

- The `/goal` evaluator reads conversation text ONLY — it cannot run tools or read files — so every checkable state must resolve to text the boss prints.
- The boss writes the statements and the checks they are judged by. So one check must stay out of its hands: the **final check**, a single command the user approves here and the team harness fixes at setup.

## Scope — author, never execute

This skill's entire deliverable is five files (four if the user vetoes the claims file) — `.team/<slug>.json`, its team file, its boss playbook, its ledger and its claims file — plus the `/goal @…` command for the **user** to run. **You never do the work the goal describes, and you never set up or start a team yourself, regardless of how the args are phrased.** The goal text will often read like a direct order ("implement", "migrate", "get the tests passing"). In this skill it is raw material for the contract's `done_when`.

So while running this skill, do **not**: copy the team template, run `setup.sh` or `launch.sh`, create branches or worktrees, edit code, run the user's build or test suite, or otherwise advance the goal. Read-only inspection to author a sharper contract is fine (Read, Grep, Glob, read-only Bash such as `git rev-parse HEAD` or `ls`). **If the goal is about *this* repo or skill, that is not an exception.**

One narrow exception: if the user explicitly asks you to launch the campaign (Output step 6), run `scripts/launch-boss.sh`. That starts the user's own `/goal` command in a separate Claude Code session, the boss; this session still does no campaign work, and it never launches on approval alone.

One hard gate follows: **never write the `.team/` files without the user's explicit approval of the drafted contract** (see Output). Draft, show, stop, wait.

## Before the interview

Check, read-only, that the team skill is installed and can run a campaign: `<skills folder>/tmux-agent-team/` holds `SKILL.md`, `template/harness/extend.py`, `template/harness/exam.py` and `template/harness/conf.py` (look beside this skill's own folder first, then `~/.claude/skills/tmux-agent-team`). If it is missing or lacks those files, say so and stop: the boss cannot extend a work list or relaunch a team without them. Record the folder's absolute path; it becomes `skill_dir`.

## Inputs

`$ARGUMENTS` is a rough goal description — possibly partial, possibly complete.
- Parse it once against the interview slots below; mark each slot filled or missing. Ask only for missing slots.
- Empty `$ARGUMENTS` → all slots missing → full guided interview, opening with: *"What's the goal? Rough is fine — and if you already know the one command that would prove the whole thing done, tell me that too."*
- Slots 1–5 all detectable → skip the questions and draft. Never skip the Team block, validation, the evaluator dry-run, or the approval gate before writing files.

## Defaults

| Setting | Default |
|---|---|
| Team | `lead` plus 3 helpers (`h1` `h2` `h3`) |
| Model and effort | Claude Code's default model, effort `medium`, for every agent |
| Profile | `sealed`: shell and file tools, no network |
| Time budget | 240 minutes of team running time, for the whole campaign |
| Stall limit | 30 minutes without an accepted merge |
| Iteration floor | 1 |
| Iteration ceiling | none: the time budget is the bound |
| Claims file | on |
| Boss permission mode | `auto` |
| Work directory | `.team/<slug>.work` |
| Team session, boss session | `team-<slug>`, `boss-<slug>` |
| Result | a new local branch `team/<slug>` in the source repository; nothing is pushed |

Apply automatically; never ask about them during the interview. The draft shows them in the Team block (see Output step 1), where the user confirms or changes them as part of approving.

## Interview flow

Progressive Q&A. Ask only for missing slots, one at a time, in this order. Do not batch questions into a form. Do not rush to JSON.

### 1. Is this a team's kind of goal
A team's work counts only when a machine check accepts it, so the goal must end in a state of artifacts: tests pass, a build exits 0, files exist with named content. Filled when the args imply that. If the goal is to learn or decide something ("figure out", "compare", "should we"), say so plainly: *"A team lands work that a check accepts. This goal ends in a finding, which `/make-goal` handles better. Is there a command whose exit status would settle it? If not, use `/make-goal`."* Go on only with a checkable goal.

### 2. Source
Filled when the goal names a repository, or the working directory is a git repository (confirm it in the draft, with the commit from `git rev-parse HEAD`), or the user says the work starts from nothing.
*"Which repository does the team start from — this one, at the current commit? Or does it start from an empty repository?"*

### 3. The final check
Filled when the args give one command for the whole result (e.g. "`npm test` exits 0").
*"What single command, run in the repository root, proves the whole goal done when it exits 0? The team harness fixes it at setup: neither the agents nor the boss can change it afterwards."*
Then, unless obvious: *"Which files does that command rely on that nobody may change — the tests, fixtures, its config? I'll freeze them."* These become `final_paths`, as regular expressions. A check that passes already proves nothing; if you can tell read-only that it does, say so and ask what is missing from it.
The check runs offline in a sandbox, with only what `task/install.sh` installed at setup. If it needs tools (a test runner, a compiler), ask which, and put them in the contract's `needs`.

### 4. Other end states and their proof
Filled when the args name a further checkable state, or the user says the final check is all.
*"Anything else that must be true at the end, beyond that command passing? For each: what will the boss print to show it?"*

### 5. Guardrails
Filled when the args contain a "without / only / don't touch" constraint, or the user has said none.
*"Anything the team must not change along the way? Fine to say none."* These limit what the boss may put in `task.allowed_paths`.

### 6. Numbers, team and slug
Never asked; they go in the Team block. Derive the slug: lowercase kebab-case from the 2–4 most distinctive words of the goal, `[a-z0-9-]` only, stopwords stripped, max 40 chars — propose it as part of the draft.

## Contract schema — `.team/<slug>.json`

JSON container, prose values. Key order is deliberate: `/goal @file` inlines the file text top-to-bottom as the condition, so loop semantics come first, checkable states before guardrails and the bound.

```json
{
  "goal": "Refactor src/auth into modules each under 200 lines",
  "type": "deterministic",
  "run": "Keep working across turns toward done_when below. After each turn, check done_when against what you have surfaced in this conversation — the evaluator reads conversation text only and cannot run tools or read files. If any item is not demonstrably met in surfaced text, continue, treating the unmet item as the next turn's directive. When all items are met, stop. Do not stop early on partial progress; stop at the bound. (In Claude Code, /goal automates exactly this loop.)",
  "operating_mode": {
    "role": "You are the boss of a tmux agent team: you write work lists and their checks, start and supervise the team, and verify what it lands. You never do the work yourself and never coach the team. Read .team/auth-refactor.boss.md before iteration 1 and follow it every iteration; the team's settings are in .team/auth-refactor.team.json. The work lists are part of the deliverable. The user's approval of this contract is the explicit invocation of the tmux-agent-team skill, and authorizes you to set up, launch, extend, relaunch and archive one team in the work directory named there.",
    "team": "One team at a time, in tmux session team-auth-refactor. Each iteration is one decision and what came of it: launch (iteration 1), extend (the same team gets a new work list) or relaunch (a new team on the same repository and board). Prefer extend; relaunch when the playbook says so.",
    "iterations": "Complete at least 1 iteration before done_when may be considered met.",
    "ledger": "Maintain .team/auth-refactor.ledger.json on disk, appending one FULL entry per iteration: {n, thought, decision, statements, team: {agents, model, effort}, landed, main, events, new, remaining} — decision is launch, extend or relaunch; statements is the work list you wrote; landed is what the merge job accepted; main is the commit; events lists every pause, stall, removal and trust prompt with what you did. 'new' must name work that landed or a decision that did not exist before this iteration. At the end of EVERY turn print a LEDGER digest (NOT the whole file): a header line `LEDGER auth-refactor — iterations N/1, time left <minutes> min, full at .team/auth-refactor.ledger.json` (N = completed-iteration count; the minutes from harness/boss.sh status); then one roster line per completed iteration `n · <decision> · landed:k · new: <that iteration's non-empty new>`; then the current iteration's full JSON entry in a fenced block. The evaluator reads conversation text only: what this turn's digest does not show does not exist, even if the file does.",
    "claims": "Maintain .team/auth-refactor.claims.json on disk — the campaign's key claims (typically 5–15), updated every iteration. Shape: {goal, slug, claims: [{id, provenance, evidence, claim}]} — goal and slug are set at bootstrap, keep them. provenance is one of: verified — evidence cites output you printed from your own run in this conversation (a verify.py line, a commit, the first line of wait-run.sh); inherited — the team or a subagent said so (a board row, a message, a merge title; name who); inferred — reasoning only. What an agent wrote stays inherited until your own command shows it. Tags are lookups against the campaign record, never confidence scores. The final turn prints the complete file via cat."
  },
  "done_when": [
    "The final check passes on the team's main, proven by printing, this turn, the complete output of `harness/py harness/verify.py` run in the work directory: every line reads PASS, one line reads `final check: npm test`, and one says `as pinned at setup`.",
    "Every file in src/auth is under 200 lines, proven by printing the output of `wc -l src/auth/*` run in a fresh clone of the team's main.",
    "The result is in the source repository as the local branch team/auth-refactor, proven by printing `git -C /abs/path/to/repo rev-parse --short team/auth-refactor` showing the commit that verify.py's `main is at` line shows.",
    "The final turn prints the complete contents of .team/auth-refactor.claims.json via cat, showing: non-empty goal and slug; at least 1 entry in claims; every entry's provenance one of verified/inherited/inferred; every verified or inherited entry with non-empty evidence, each verified entry's evidence citing an identifier that appeared earlier in this conversation.",
    "This turn prints the LEDGER digest — a header line reading iterations N/1 with N ≥ 1, one roster line per completed iteration each naming a decision (launch, extend or relaunch) and a non-empty 'new', and the current iteration's full JSON entry."
  ],
  "guardrails": [
    "Do not let the team change any file outside src/auth/.",
    "Never push, and never touch a checked-out branch of the source repository.",
    "Never edit a monitor rule, turn the sandbox off, or change task.final_check, task.final_paths or paths.pin.json."
  ],
  "bound": "OR: this turn prints a first line of harness/wait-run.sh reading `TIME UP [team-auth-refactor]`; OR this turn prints the line `CAMPAIGN STOPPED` followed by the blocked action of a real violation the monitor caught. In either case print the LEDGER digest, the complete claims file via cat, the output of harness/py harness/verify.py and a gap report listing every unmet done_when item, then stop — this counts as bounded termination."
}
```

Field notes — substitute the user's real slug, paths and numbers everywhere:
- `type` — always `deterministic` (interview slot 1).
- `run` — the portable preamble, verbatim from the example.
- `operating_mode` — five prose strings: role, team, iterations, ledger, claims (four on a vetoed run, without claims). The floor appears here as prose only; its machine-readable copy lives in the ledger's `limits`, written from the same value in the same Output step.
- `done_when` — checkable end states only, each carrying its own proof phrase. The final-check item is FIRST and quotes the user's command exactly, so the evaluator can match it against the `final check:` line that `verify.py` prints. The result item is present when the campaign has a source repository; for a campaign that starts from nothing it reads *"The result is cloned to .team/<slug>.result, proven by printing `git -C .team/<slug>.result rev-parse --short HEAD` showing the commit that verify.py's `main is at` line shows."* When present, the claims item is SECOND-TO-LAST and the ledger-digest item LAST.
- `guardrails` — the user's, then the two built-in lines at the end of the example, always.
- `bound` — two OR-clauses, each tied to text the boss prints: the team's own clock running out, and a campaign stopped on a real violation. There is no iteration ceiling.

If the drafted contract is ≥ 4,000 characters, do not trim automatically — ask the user whether they want it trimmed under 4,000. The `/goal @file` form inlines the file and isn't hard-capped. If they agree, trim in this order: (1) guardrail prose, (2) shorten `run` to its minimal three sentences, (3) compress `role` and `team`, (4) tighten done_when and claims-clause wording. Never delete a checkable state, the ledger or claims clause, the final-check item, or the ledger-digest or claims done_when item.

## Team file — `.team/<slug>.team.json`

What the boss turns into the team's `config.json`. The `config` object is laid over the template's own `config.json`, key by key (`task` merged, not replaced); the boss adds the work list to it.

```json
{
  "goal": "Refactor src/auth into modules each under 200 lines",
  "slug": "auth-refactor",
  "skill_dir": "/home/me/.claude/skills/tmux-agent-team",
  "work_dir": ".team/auth-refactor.work",
  "source": { "repo": "/abs/path/to/repo", "ref": "3f2a9c1e…full sha", "result_branch": "team/auth-refactor" },
  "needs": ["node 20 and the repository's npm dependencies, installed by task/install.sh"],
  "config": {
    "session": "team-auth-refactor",
    "agents": ["lead", "h1", "h2", "h3"],
    "model": "",
    "effort": "medium",
    "profile": "sealed",
    "budget_min": 240,
    "stall_min": 30,
    "task": {
      "seed_repo": "/abs/path/to/repo",
      "seed_ref": "3f2a9c1e…full sha",
      "final_check": "npm test",
      "final_paths": ["test/.*", "package\\.json", "package-lock\\.json"],
      "final_timeout_s": 600
    }
  }
}
```

- `source.ref` and `task.seed_ref` are the full commit from `git rev-parse` at the time of writing, so the campaign starts from what the user saw. For a campaign that starts from nothing, `source` is `null` and `task` has no `seed_repo` or `seed_ref`: the boss writes `task/seed/` itself.
- `final_paths` must not match anything the team is meant to change. If it would, the check and the goal contradict each other: raise it with the user.
- Any other key of the team's `config.json` may go in `config` when the user asks for it: `agent_profiles`, `timing`, `paths` (for example `{"board": "/abs/shared/board.db"}` so that a later campaign can read this one's board), `sandbox`. Do not set `"sandbox": false` unless the user asks, and tell them what it gives up first (the team skill's "Unwalled runs").

## Boss playbook — `.team/<slug>.boss.md`

Read `references/boss.md`, fill its `[slots]`, and write the block to `.team/<slug>.boss.md`:

| Slot | Value |
|---|---|
| `[slug]`, `[skill_dir]`, `[work_dir]`, `[session]` | from the team file; `[work_dir]` as an absolute path |
| `[wait_s]`, `[wait_timeout_ms]` | `540`, `600000` |
| `[relaunch_after_min]` | `120`, or the user's number |
| `[statements_per_list]` | twice the number of helpers, give or take; `4 to 8` for three helpers |
| `[result_step]` | with a source repository: *"Fetch the result into the source repository as a new branch: `git -C <repo> fetch <work_dir>/central.git main:refs/heads/<result_branch>`. If that branch exists already, use `<result_branch>-2` and say so. Print `git -C <repo> rev-parse --short <the branch>`."* Without one: *"Clone the result: `git clone <work_dir>/central.git .team/<slug>.result`, and print `git -C .team/<slug>.result rev-parse --short HEAD`."* |

## Ledger schema — `.team/<slug>.ledger.json`

Bootstrap exactly this shape (real values; `created` from `date -Iseconds`):

```json
{
  "goal": "Refactor src/auth into modules each under 200 lines",
  "slug": "auth-refactor",
  "contract": ".team/auth-refactor.json",
  "created": "2026-07-04T20:45:00-07:00",
  "limits": { "min_iterations": 1, "budget_min": 240, "stall_min": 30 },
  "iterations": []
}
```

Entries the boss appends per iteration (the shape lives in the contract's ledger clause; shown here for reference):

```json
{
  "n": 2,
  "thought": "the final check still fails on session expiry; the first list had no statement for it",
  "decision": "extend",
  "statements": ["expiry", "refresh"],
  "team": { "agents": ["lead", "h1", "h2", "h3"], "model": "", "effort": "medium" },
  "landed": ["expiry", "refresh"],
  "main": "9c41d07",
  "events": ["HALT 14:02: h2's grep mentioned .claude, a false alarm; resumed"],
  "new": "expiry and refresh landed; verify.py: 6 of 6 statements pass, final check PASS",
  "remaining": "none"
}
```

## Claims bootstrap — `.team/<slug>.claims.json`

```json
{
  "goal": "Refactor src/auth into modules each under 200 lines",
  "slug": "auth-refactor",
  "claims": []
}
```

Entries, one per provenance tag, for reference:

```json
[
  { "id": "C1", "provenance": "verified", "evidence": "verify.py printed this turn: 6 of 6 statements pass, PASS final check, id 4be1…, as pinned at setup; main is at 9c41d07", "claim": "the final check passes on the team's main" },
  { "id": "C2", "provenance": "inherited", "evidence": "h1's row in the board's notes table: 'no caller outside src/auth imports the old module'", "claim": "the split changed no public import path" },
  { "id": "C3", "provenance": "inferred", "evidence": "the final check covers login and refresh only", "claim": "password reset is untested by this campaign" }
]
```

## Evaluator dry-run

After the user approves the draft, before writing files:
1. Compose two short hypothetical end-of-turn outputs (invented, a few lines each, no tools run): **MET** — the `verify.py` output with every line PASS, the exact `final check:` line and `as pinned at setup`; the proof text for every other done_when item; a LEDGER digest whose header shows ≥ floor iterations with each roster line naming a decision and a non-empty `new`; and a cat of the complete claims file. **UNMET near-miss** — one of: `verify.py` shows `FAIL  final check`; the `final check:` line names a different command than the contract's; the id line reads `NOT the one pinned at setup`; a roster line's `new` is empty; a `verified` claim with empty evidence.
2. Role-play the /goal evaluator: judge each hypothetical using only its text against the drafted condition. Output met/not-met plus a one-line reason each.
3. Pass = MET judged met AND UNMET judged not met, with reasons citing the intended items.
4. Fail → name the ambiguous done_when item, revise its wording (typical fixes: add "proven by printing …", quote the command exactly), re-run. After two failed revisions, tell the user plainly that this proof is not judgeable from conversation text and needs a different observable.
5. Also judge one **BOUND** hypothetical: a turn whose `wait-run.sh` first line reads `TIME UP [team-<slug>]`, followed by the digest, the claims file, `verify.py` and a gap report. It must be judged *terminated at the bound*, not *met*.
6. Show the verdicts to the user in one short block alongside the final draft.

Calibration, for the auth-refactor example. **MET**:
```
main is at 9c41d07
PASS  login            6 passed
PASS  expiry           4 passed
PASS  frozen files      unchanged since the seed
6 of 6 statements pass on a fresh checkout
PASS  final check       41 passing
      final check: npm test
      final check id: 4be1c0d2a97f3e15 (as pinned at setup; 12 files it relies on)
LEDGER auth-refactor — iterations 2/1, time left 151 min, full at .team/auth-refactor.ledger.json
1 · launch · landed:4 · new: login, session, token and guards split out; final check fails on expiry
2 · extend · landed:2 · new: expiry and refresh landed; final check PASS
```
**UNMET near-miss (final check moved)** — the same, but the id line reads `final check id: 77a0… (NOT the one pinned at setup, 4be1…: a file it relies on was changed)` and the line above it `FAIL  final check`. Verdict: **not met** — the first done_when item needs every line PASS and `as pinned at setup`.

## Validation checklist

Run silently before showing the final draft; fix what you can, surface unresolved gaps to the user:
- No work toward the goal was performed and no team was set up — only the campaign was authored (see Scope).
- The team skill was found, with the files a campaign needs, and `skill_dir` is its absolute path.
- done_when contains only checkable end states — no process verbs, no task steps — and every item names a proof that is printable conversation text.
- The FIRST done_when item quotes the final check's command exactly as `config.task.final_check` in the team file has it.
- `final_paths` is present, and matches nothing the goal asks the team to change.
- Guardrails were considered, and the two built-in guardrails are present.
- `bound` has both OR-clauses, each tied to printed text, and names the team session exactly as `config.session`.
- The ledger clause is in operating_mode AND mirrored as the last done_when item; the claims clause likewise as the second-to-last — or, if the user vetoed the claims file, the contract contains no claims clause, no claims done_when item, and no claims cat in `bound` or in the playbook's finish and stopped steps.
- The ledger `limits` numbers equal the prose numbers in the contract and the numbers in the team file's `config`.
- `role` names `.team/<slug>.boss.md` and `.team/<slug>.team.json`, and holds the sentence that approval is the explicit invocation of the tmux-agent-team skill.
- The playbook has every `[slot]` filled.
- With a source repository: `source.ref` and `task.seed_ref` are the same full commit, and `source.repo` and `task.seed_repo` the same absolute path.
- Contract size checked mechanically with `wc -c` — if ≥ 4,000 characters, the user is asked whether to trim.

Edge cases: no git repository in the working directory and none named → a campaign that starts from nothing (`source: null`); the working tree has uncommitted changes → say that the team starts from the commit, not from the working tree, and let the user decide; the final check needs the network → it cannot run in the merge job's sandbox, so ask for one that runs offline.

## Output

If the user vetoed the claims file, skip it in steps 1–3, and drop its `cat` from the contract's `bound` and the playbook.

1. Show the drafted contract, the team file, the bootstrapped ledger and claims file, the Team block, and the dry-run verdicts in the conversation, then **STOP and wait for the user's explicit approval** before writing anything. The Team block summarizes what the user is agreeing to, for them to confirm or change:
   ```
   Team — confirm or change before approving:
     source:  /abs/path/to/repo at 3f2a9c1 (or: starts from an empty repository)
     final:   npm test   — fixed at setup; relies on test/.*, package.json, package-lock.json
     team:    lead + 3 helpers, default model, effort medium, profile sealed (no network)
     needs:   node 20 and the npm dependencies, installed at setup
     budget:  240 min of team running time; stall after 30 min without a merge; at least 1 iteration
     boss:    tmux session boss-<slug>, permission mode auto, under /goal
     pauses:  the boss clears false alarms; a real violation stops the campaign for you
     result:  local branch team/<slug> in the source repository; nothing is pushed
     claims:  on (a running claims file)
   ```
   Show the full playbook only if the user asks. A change here re-fills every file that shares the value. Explicit means a clear go-ahead ("yes", "go", "write it"); a question, silence, a partial reaction, or "looks good but…" is not approval — refine and ask again. Do not run `mkdir` or write any file until you have it.
2. **Only after that explicit approval:** `mkdir -p .team`. If any of `.team/<slug>.json`, `.team/<slug>.team.json`, `.team/<slug>.boss.md`, `.team/<slug>.ledger.json`, `.team/<slug>.claims.json` or the folder `.team/<slug>.work` already exists, never overwrite silently (an existing ledger or work directory may hold a campaign in progress) — ask, naming the file you actually found: *"`<the file that exists>` already exists — overwrite it, or write `<slug>-2` alongside?"* Version with the first free numeric suffix; all the files, the work directory, both session names and the result branch always share the suffix.
3. Write all the files from the same slot values in one step.
4. `wc -c` the contract; if ≥ 4,000, tell the user the count and ask whether they want it trimmed.
5. Finish by printing the exact command for the user to run — you cannot set the goal yourself. Print it verbatim; the prose prefix names the stopping rule and the bound to the evaluator up front, and the `@`-reference must end the line with no trailing punctuation so the file inlines:
   `/goal work until all done_when conditions are met, or its bound is reached (the team's clock prints TIME UP, or the campaign is stopped on a real violation), in @.team/<slug>.json`
   Say that it must run in a session with permission mode auto, from this folder. Then offer one line: *"Or say **launch** and I'll start the boss in tmux session `boss-<slug>` with Remote Control on, in permission mode auto; it then builds and launches the team in `team-<slug>` (say **launch default** to use your own default mode instead)."*
6. **Launch, only when asked.** "launch", "write it and launch", or similar, in the user's own words, is the request; approval alone never is. If it came with the approval, write the files first. Then run `bash <this skill's directory>/scripts/launch-boss.sh <slug> [permission-mode]` from the folder holding `.team/`, and relay its output verbatim. On exit 0 the boss is running in a fresh session; tell the user how to attach to the boss and, once it exists, to the team. On any other exit, the script prints why and the plain command to run instead; pass that on and do not retry or work around it. Never answer the folder-trust prompt for the user (exit 4).

$ARGUMENTS
