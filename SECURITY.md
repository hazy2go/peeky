# Security

Please report problems privately through [GitHub security advisories](https://github.com/hazy2go/peeky/security/advisories/new). Only the latest release gets fixes.

## What Peeky can touch

- It starts two programs, `claude` and `codex`, with fixed arguments and without a shell. Nothing from their answers is ever run.
- It looks for them only in `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`.
- It runs them in an empty temporary folder with Claude Code hooks and MCP servers off, so project settings don't apply. Hooks set by a company administrator still run.
- It stops a tool that takes longer than 45 seconds and ignores oversized answers.
- It saves one setting, the sync interval. Usage numbers stay in memory.

Peeky uses Apple's hardened runtime. It can't use the App Sandbox, because sandboxed apps can't start your installed command line tools. It is signed ad hoc and not notarized.
