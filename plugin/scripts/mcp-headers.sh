#!/bin/sh
# trove plugin MCP headersHelper (#410): prints the MCP entry's headers as one JSON object. With an activation token in
# ~/.trove/token.json it is the Authorization header trove's /v1/mcp takes; without one it is {}, which leaves Claude Code
# free to try OAuth (a helper's Authorization header turns OAuth off, measured on 2.1.330: docs/install.md § The plugin).
tok=$(tr -d '\n' 2>/dev/null <"$HOME/.trove/token.json" | sed -n 's/.*"token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
# The Claude Code process this runs under, and its host (#996): Claude Code gives a helper no session id, so the
# plugin's client hook names each process's session to the server, and explicit search leaves that session's rows out.
# The hook names the session by CLAUDE_PID, so take that when Claude Code gives it to the helper too; else the helper runs
# under a shell Claude Code starts, so the process is an ancestor named claude; with none, no header.
pid=; p=$PPID; i=0
case ${CLAUDE_PID:-} in ''|*[!0-9]*) ;; *) pid=$CLAUDE_PID; i=4 ;; esac
while [ "$i" -lt 4 ] && [ -n "$p" ] && [ "$p" -gt 1 ] 2>/dev/null; do
  c=$(ps -o comm= -p "$p" 2>/dev/null) || break
  if [ "${c##*/}" = claude ]; then pid=$p; break; fi
  p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ') || break
  i=$((i + 1))
done
# uname -n is gethostname(), what the hook sends; some minimal images have no hostname binary. The server strips both alike.
host=$({ uname -n || hostname; } 2>/dev/null | tr -cd 'A-Za-z0-9.-')
h=
[ -n "$tok" ] && h="\"Authorization\": \"Bearer $tok\""
if [ -n "$pid" ] && [ -n "$host" ]; then
  h="${h:+$h, }\"X-Trove-Client-Pid\": \"$pid\", \"X-Trove-Client-Host\": \"$host\""
fi
echo "{${h}}"
