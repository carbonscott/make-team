---
description: "Retired skill, kept only so that an old link explains itself: make-team is no longer maintained and does nothing. For one session that scales up with subagents see /make-goal; for a team of sandboxed agents see /tmux-agent-team."
---

# make-team — retired

make-team was retired on 2026-12-16 and does nothing now. Do not interview, write a contract, or launch a boss from this skill.

Tell the user, in one or two lines:

- To scale up in one session (subagents, bounded by iterations under `/goal`), use **`/make-goal`**.
- To run a team of sandboxed Claude Code agents (a lead and helpers, bounded by a time budget), use **`/tmux-agent-team`**. It now plans a run the way make-goal does, through interview pages, and its boss follows the runbook instead of the `/goal` loop.

Then stop. The former instructions are in this repository's history (`git log -- SKILL.md`); the installed link `~/.claude/skills/make-team` is the user's to remove.
