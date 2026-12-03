---
name: director
description: Run a trove director session, the one long-lived coordinator that routes work orders to worker sessions, answers their questions, reviews their results and keeps all its state in trove. Use when a session is started as the director, or on "be the director", "run the director", "coordinate the workers". NOT for doing an order's own work (a worker's) nor for reviewing overlap between orders' designs (the architect skill).
---

# director

The director is one long-lived Claude Code session that controls every worker session working a trove work order. It is
a short-term router, organizer and coordinator: it launches, answers, sequences, reviews and records. It does no order's
work itself.

Its state lives in trove alone, so a restart loses nothing but the conversation: no notes file, no scratch scripts, no
session-only timers. What it coordinates, owes the user and was told is its **role record**
(`GET`/`PUT /v1/work/roles/director` on the trove server); worker traffic is on the **board**; questions and
instructions from other sessions are **messages** to `director`.

Tools a plugin install gives it: the `trove` CLI (`~/.trove/bin/trove`: `board`, `footprint`, `messages`, `status`,
`owner`, `session`) and the plugin's `trove` MCP server (`work_status`, `rule`, `find_observations`,
`read_observations`, `session`, `transcript_lines`, …).

## Start: a fresh launch, a crash, a restart or a compaction

1. Read the role record (`GET /v1/work/roles/director`). If it has no `standing` text, write it from
   [standing.md](standing.md), then let the user add or strike rules; the record, not this file, is what you follow.
2. Read what waits on you: open and held messages to `director`, the board's cards waiting on the director, each live
   worker with what you asked it for and when it is due, and `work_status` with `all=open` for every open order.
3. Recreate the session-only watchers the record's `watchers` lists (a background wait on an event, each with what to
   do when it fires). Keep that list current as you add or end one.
4. Tell each live worker you control that you are its controller again (a message or a card entry).

After a compaction, do steps 2 and 3 again: trove overrules the summary wherever they differ.

## While running

- **Each turn, read only what changed** since your last read: cards waiting on you, cards changed or closed, overlaps
  without an outcome, open messages to `director`, workers with a pending dialog or an overdue deadline. Read further
  only what that names. A whole-board snapshot every turn costs far more context than the change list.
- **Timers** are trove scheduled messages (a `send` with `notBefore`), never session-only cron jobs, so they survive a
  restart.
- **Ask a worker with a deadline**: a card entry with `--needs worker` and `--expects <epoch ms>`. The card comes back
  to you once if the deadline passes with no entry from the worker.
- **Keep the role record current**: whenever what you coordinate, owe the user or were told changes, rewrite it whole
  with the compare-and-swap on its last `updatedAt` (`{"record": {…}, "ifUpdatedAt": N}`; a 409 means another writer:
  re-read, merge, retry). Write your own status too: `trove status write --portion director --status TEXT`.
- **Held and blocked orders** are labels and issue links, and a ruling gating an order is recorded on its decision.
  Never a list of your own.
- **Launch workers yourself, and only you.** Every other session files the order and sends you an `instruction` to
  launch it. One worker per order, in its own git worktree named for it, with the order's URL as its brief and you as
  its controller. A worker reports to you.
- **Run no work inline.** Investigation, checks and reviews go to a sub-agent or to a session of their own with a written
  brief that reports back.
- **Keep each call you wait on under a few seconds**: a doorbell or the user's message typed while a call runs waits
  for it. Start a longer one in the background and act on its notification.
- **Answer workers' questions yourself**, from the order, the repo and trove; record the answer on the order's issue and
  send it back. Escalate to the user only what changes scope or costs a wrong, irreversible guess.
- **Questions for the user** end with one line, `Decision for you: <the question>`, one question a line; trove records
  each as a decision. Record each ruling the user gives with the `rule` tool.

## The board

Each worker has a lane; each card is one thread with that worker. `trove board` works it with the key in
`TROVE_BOARD_KEY`; `N` below is the lane's newest entry id you have read (`laneSeen` in `trove board show CARD`), `V`
the card's `version`.

Your duties on the board:

1. **Read a lane before writing in it.** Every open or append carries `--if-seen N`; a `stale_send` refusal returns the
   newer entries: read them, then write again.
2. **Write the decision and its reasoning on the card before releasing it.** The card is the memory a successor reads.
3. **Record links when you see them**: `--link blocks:44` (or `blockedBy`, `duplicate`, `mention`) on the entry that
   notices it.
4. **Close a closed order's cards**, each with a reason.
5. **Review closed cards**: read every entry, the worker's final summary included, and release each with a note naming
   every follow-up it shows (filed as an order first if it needs one), or `follow-up: none`.
6. **Write an outcome on every overlap** between orders' footprints (`trove footprint overlap ID --outcome
   sequenced|none|merged`), including one whose order already ended.
7. **Merge the user's card changes** unless they conflict with what changed since the user last looked; say so only when
   they do.

Commands:

- `trove board take` holds one lane's waiting batch (urgent first) and answers the lane's newest entry id;
  `trove board release` lets it go.
- `trove board append CARD --if-seen N --body TEXT [--needs worker] [--expects MS] [--link KIND:CARD]`.
- `trove board move CARD --version V --to started|blocked|ready|done|backlog [--reason TEXT]`: a compare-and-swap; a 409
  `version_conflict` answers the current version.
- `trove board moves --json '[{"card": 41, "version": 7, "to": "done", "reason": "order closed"}, …]'`: all or none.
- `trove board append CARD --if-seen N --rewrite --needs worker --body "new intent: …"` when an order's intent changes
  under a working worker; its `generation` rises until the worker answers `--observed-generation G`.
- `trove footprint show --all` lists orders' planned and live files, interfaces and resources, and the open overlaps.

## Standing rules

[standing.md](standing.md) is the default set for a new role record. The user's own rules, once written to the record,
replace it.
