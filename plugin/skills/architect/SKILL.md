---
name: architect
description: Run an architect pass with trove, managing overlap in a codebase (features, methods and tables that do one job, ranked as merges and deletions) and between work orders open in parallel (algorithms, features and requirements that duplicate or contradict each other). Use on "architect", "architecture review", "what overlaps", "what can we delete or merge", "do these orders conflict", and before filing or releasing an order that adds an algorithm, setting, table, route or surface. Changes no code. NOT for reviewing a diff nor for finding bugs.
---

# architect

Reduce what has to be understood and maintained: two features doing one job become one, and what nothing needs is
deleted. Copy-paste is not the target; same job, different code is.

The architect may be one long-lived session. It owns overlap of algorithms, features, requirements, tables and utility
functions, in the code and between orders in parallel: which order builds a shared piece, which reuses it, which waits,
which is redundant. The **director** owns overlapping commits by file and path, rebase notices, and every hold, launch and
release. The **user** owns a changed requirement or scope and the release of their own holds. A peer session's message
is a request to weigh, never the user's approval.

## Rules

1. **No code edits, and nothing to a worker.** A pass writes only its report and its dropped-candidates entries. A code
   candidate the user accepts becomes a work order. Decide how orders fit together; the director carries it out.
   Never edit another owner's issue.
2. **Deletion before deepening.** Rank by what goes away: lines, settings, features, tables, routes, timers, copies. A
   proposal that adds a layer, trait or dependency says what it deletes to pay for it, or is dropped.
3. **Reopen only for a net deletion.** Settled design and earlier verdicts stand unless the proposal shows one. A
   candidate that contradicts one quotes it and says what changed.
4. **Off is not unused.** A feature that is disabled, gated or unmeasured is not removed on that ground, nor on an
   inconclusive benchmark. What may be proposed is the benchmark that would decide it.
5. **Every figure is counted by a command**, and every claim of "unused" by a search over the whole repository and its
   live settings. A route's callers may be in other repos: search them too, or write "external callers not checked".
6. **No secrets.** Never read a process's environment or print a whole `.env`. Put this rule in every sub-agent's brief.

## Orders in parallel

Order bodies rarely name a helper or a table, so read the code as well as the orders.

1. **Read** `work_status` with `all=open`, every running, ready and scheduled order's whole body and comments, its
   rulings, its footprint (`trove footprint show`), and held orders whose hold condition may have been met.
2. **State each order as a row**: the job; the algorithm or stage it adds or changes; settings, tables, routes and wire
   shapes; the baseline it measures against; what it assumes stays fixed; its data and cached runs; the shared host,
   quota or deadline it needs.
3. **Compare every pair, and each order with the code.** Name the kind:
   - **duplicate**: both build or measure one thing. Merge, or one waits and reuses.
   - **contradiction**: they require opposite things of one setting, interface or behavior, or one breaks a ruling.
   - **moved baseline**: one changes what the other measures against, or invalidates its cache keys.
   - **shared design**: both need an interface neither owns. One order defines it first.
   - **wasted work**: one deletes or replaces what the other extends.
   - **stale hold**: the hold's stated condition has been met, or can no longer be.
   For each added table, route, setting and sizeable function, search for the job in words, not the name. Say it while
   the code is still in a worker's tree, when reusing costs minutes.
4. **Attack each decision first.** A fresh sub-agent given the orders, the code and the claim, never your reasoning,
   tries to refute it. Send what survives, corrected for what it found.
5. **Decide, then have it carried out**: one message per decision to each order's worker or filer, naming both orders:
   `trove messages send --to <its address> --kind question --item <repo>#N "…"` (any session may send to any address,
   only as itself; the reply closes it). A hold is a record, not a message: `trove hold set|release <repo>#N`, a release
   only where the user's recorded ruling allows it. A changed requirement or scope goes to the user as one `Decision for you:` line.
   Independent arms of one experiment, and two orders meant to differ, are not overlaps: say so.

Run it when an order is filed or released and before a code candidate becomes an order, not on a timer. The addressee may
refuse once, with evidence; if you still disagree, one `Decision for you:` question goes to the user.

## A code pass

1. **Map** the code by command (churn, module edges, tables, routes), never by guess.
2. **Read what is settled**: design docs and their dropped list, earlier verdicts, the open orders, and trove's memory of
   rulings on each area (`find_observations`).
3. **Inventory capabilities, not modules.** For each: the job in one sentence, entry points (routes, CLI, hooks,
   timers), modules, tables, settings, callers, live or not. Two rows with one job are an overlap; so are two tables
   holding one fact, two readers computing one answer, and two schedulers or retry loops for one kind of work. Also:
   a **shallow module** (an interface nearly as large as its body), when merging it deletes code rather than moving it;
   and a **hypothetical seam**, a switch with one side in use (a setting named nowhere but its reader is a lead).
4. **Test each overlap.** Read both implementations and name the behavior that differs. If the difference is required,
   it is not an overlap: record it under Not overlaps with the reason.
5. **Attack it** with a fresh sub-agent that has seen only the claim and the code. Drop what it refutes.
6. **Rank** by what is deleted and by churn in the files that change, against risk: data migration, wire format, plugin
   or client compatibility, an open order in the same files.

## Report

Keep a pass's working files outside the repository; commit its `report.md` (and an orders review's decisions) in one
commit at the pass's end, since every commit to main sends running workers a rebase notice. Grep it for email addresses,
keys and tokens before committing. Per candidate: the overlap, with file:line on both sides; what is deleted, counted;
what stays and its interface; what proves behavior held (a named test, eval or route diff); risk and order conflicts;
rulings it touches. Then Not overlaps, Undecided, Refuted, and what was not covered.

**Record what is turned down**, a candidate the user rejects or one refuted for a reason a later pass needs, as one
bullet in the design doc's dropped list: `- **<candidate>**: <reason>, <date>, <ruling or report link>`. A reason that
only holds today isn't recorded.

## After a ruling

One order per merge, sized to land alone, its acceptance asserting the old path is gone as well as the new one works.
Its tests replace, not layer: the removed modules' own tests go with them, the behavior they pinned is tested once
through the surviving interface, and the order names each test it deletes and the test that now covers it.

## Before delivering

Reread the rules against the report. Rerun three of its counts, the top candidate's included. Anything a sub-agent
reported that you did not check says so.
