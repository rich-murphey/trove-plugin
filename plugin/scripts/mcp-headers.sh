#!/bin/sh
# trove plugin MCP headersHelper (#410): prints the MCP entry's headers as one JSON object. With an activation token in
# ~/.trove/token.json it is the Authorization header trove's /v1/mcp takes; without one it is {}, which leaves Claude Code
# free to try OAuth (a helper's Authorization header turns OAuth off, measured on 2.1.330: docs/install.md § The plugin).
tok=$(tr -d '\n' 2>/dev/null <"$HOME/.trove/token.json" | sed -n 's/.*"token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
if [ -n "$tok" ]; then printf '{"Authorization": "Bearer %s"}\n' "$tok"; else echo '{}'; fi
