# trove plugin

The Claude Code plugin for trove: hooks that record what your sessions do, the trove MCP tools, and skills (trove
memory, director, architect). It needs a trove account; the first session starts the login.

## Install

```
/plugin marketplace add rich-murphey/trove-plugin
/plugin install trove@trove-plugin
```

Then turn on auto-update: `/plugin` > Marketplaces > trove-plugin > Enable auto-update. Text releases (skills,
hooks) come out daily and need no new binary; the plugin downloads the binary it pins on its own.

This repository is written by trove's release job only. Issues and changes go to trove.
