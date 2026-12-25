# Peeky and the terms of service

Checked on 25 December 2026. This is a developer's reading, not legal advice. Terms change, so check the linked pages.

## Anthropic

**The [Consumer Terms](https://www.anthropic.com/legal/consumer-terms)** forbid access "through automated or non-human means, whether through a bot, script, or otherwise", except with an API key "or where we otherwise explicitly permit it".

Peeky doesn't access claude.ai. It starts Claude Code, whose [non-interactive mode](https://code.claude.com/docs/en/headless) is made for scripts. Sending `/usage` as a prompt and reading the structured report is described in Anthropic's [Agent SDK reference](https://code.claude.com/docs/en/agent-sdk/typescript#sdkusagereport).

**The [Claude Code legal page](https://code.claude.com/docs/en/legal-and-compliance)** adds rules for developers:

| Rule | Peeky |
|---|---|
| Don't "collect, store, or intermediate Claude.ai credentials or session tokens" | Never reads or handles them |
| Don't offer Claude.ai login in your own app | Has no login |
| Don't route requests through plan credentials on behalf of users | Has no server. Your own Claude Code runs on your own Mac, and no model request is made |
| Don't modify the Claude Code binary | Runs your installed copy unchanged |
| Don't use Anthropic's names or logos as your own | Own name and icon. "Claude" appears only as plain text to say what the numbers are |

## OpenAI

The [Terms of Use](https://openai.com/policies/row-terms-of-use/) forbid to "automatically or programmatically extract data or Output". Peeky doesn't read ChatGPT or any output. It asks for your limits through the [app-server](https://github.com/openai/codex/blob/main/codex-rs/app-server/README.md), the interface OpenAI publishes for programs that work with Codex.

## What the terms leave open

- We found no sentence from either company that names timed usage checks as allowed or forbidden. Peeky therefore syncs at most every 15 minutes on its own, waits longer after failures, and has a manual-only setting.
- Anthropic asks companies that run Claude Code inside their own products or services to accept its Commercial Terms. Peeky doesn't include, install or host Claude Code. If you want to build Peeky into a commercial product, read that page first.

If you want the most careful setup, choose **Automatic sync > Off, manual only**. Peeky then syncs once when it starts and whenever you press **Sync now**.

If Anthropic or OpenAI objects to anything here, please [open an issue](https://github.com/hazy2go/peeky/issues) and it will be changed.
