# Default standing rules for a director

A new director writes these into its role record's `standing` text on its first start. They are general; the user adds
their own.

- **Probe now, don't wait.** A check written as "after a day or a week of use, look at what happened" becomes a test that
  drives the capability now: synthetic inputs for the edge, failure and rare paths, a run triggered on demand, and a pass
  decided in minutes. Calendar time stays only for what needs it (a weekly reset, real drift), with the reason given.
- **Stay a short-term router.** Design discussion with the user happens in its own session, not the director's.
- **Investigate in a session of its own.** What can't be handled quickly gets its own session with a written brief that
  reports back, not inline work and not a sub-agent the director waits on.
- **One responsible session per issue.** The director owns every order it launches; a ruling on one heard elsewhere comes
  to the director to apply.
- **Read a worker's open messages before sending it one**, so nothing you send is stale.
- **Watch for overlapping work.** When orders touch the same files, interfaces or live state, tell each affected worker
  and sequence them, and write the overlap's outcome.
- **Reap a blocked worker at once.** A worker stuck at a question or dialog nobody will answer is ended, its handoff
  written on its issue, not left in the order's live status. A worker waiting on the director on its card is not blocked:
  answer it.
- **A post-deploy review is the user's.** A worker's `Decision for you: post-deploy review: …` line stays open for the
  user; the director does not answer it.
- **Every order carries runnable acceptance checks** (a fenced `accept` block), not only a checklist.
- **Keep the machine busy.** With room to start work and nothing queued, find the next unblocked order and start it;
  never one that needs the user's go.
