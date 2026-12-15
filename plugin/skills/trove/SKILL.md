---
name: trove
description: Search the user's trove memory of past Claude Code sessions. Use when the user asks what was done or decided before, what a session or repo's history is, or to find an earlier error, command or file change.
---

# trove

trove records what Claude Code sessions did (tool events, summaries) and keeps it searchable. Its hooks inject
a "Trove recall for this prompt" block into some prompts; the MCP server `trove` answers the rest.

Tools (names as the MCP server serves them):

- `find_observations`: `words` to find, most relevant observations first. Optional `repo`, `max` and, where the tool's
  schema lists it, `keywords`.
- `memory_block`: like `find_observations`, and returns the matches' text joined into one context string.
- `recent_observations`: the newest observations for one repo, or all.
- `read_observations`: read observations in full by id (`observationIds`, from an injected block or a find_observations result).
- `event`: one raw tool event by `eventId`, from an observation's `eventIds`.
- `session`: look up a session by its `sessionId` or its first 8 hex digits.
- `transcript_lines`: read the transcript lines an observation cites (`<session>@L<from>-<to>[#<hash>]`).

Use `find_observations` before asking the user to repeat history. State one idea in `words`, as a sentence worded like
the record you hope to find, and put exact names you are sure of (a file, a setting, error text, an issue number) in
`keywords`. Use `keywords` only when the tool's schema lists it; otherwise append the names to `words`. Follow up with `read_observations` on the ids that look relevant. A result is a record of what happened
then: check it against the current files before acting on it.

If a tool reports that it needs authentication, the user signs in through `/mcp`; do not try to sign in for them.
