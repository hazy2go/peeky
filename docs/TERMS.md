# Peeky and the terms of service

Checked on 25 December 2026. This is a developer's reading, not legal advice or a promise. Terms change, so check the linked pages.

**In short:** we found no rule that clearly forbids what Peeky does. Some rules don't clearly allow it either. Those are listed below, and Peeky's defaults follow the careful reading.

## Clear

| Rule | Peeky |
|---|---|
| Anthropic: don't "collect, store, or intermediate Claude.ai credentials or session tokens" ([legal page](https://code.claude.com/docs/en/legal-and-compliance)) | Never reads or handles them |
| Anthropic: don't modify Claude Code, and don't "remove, disable, or restrict any authentication method" (same page) | Runs your installed copy unchanged, with your own login settings |
| Anthropic: don't "route requests through Free, Pro, Max, or Ultra plan credentials on behalf of their users" (same page) | Has no server and sends no model requests. Your own Claude Code runs on your own Mac |
| Anthropic and OpenAI: no scraping, reverse engineering or getting around limits | Uses documented commands and only shows the limits |
| OpenAI: the [app-server](https://developers.openai.com/codex/app-server) is for "a deep integration inside your own product" | Uses its documented `account/rateLimits/read` and identifies itself as Peeky |

## Not fully clear

**Automated access.** Anthropic's [Consumer Terms](https://www.anthropic.com/legal/consumer-terms) forbid access "through automated or non-human means, whether through a bot, script, or otherwise", except with an API key "or where we otherwise explicitly permit it". Anthropic offers [`claude -p`](https://code.claude.com/docs/en/headless) for "scripts and CI/CD" and documents [`/usage` as a prompt](https://code.claude.com/docs/en/agent-sdk/typescript#sdkusagereport). No page we found says anything about checking plan limits on a timer. For this reason Peeky syncs only when you open it or press **Sync now**. Automatic sync is your choice, runs when Peeky starts and then at most every 15 minutes.

**"Rate limits" in other products.** The [Agent SDK page](https://code.claude.com/docs/en/agent-sdk/overview) says: "Unless previously approved, Anthropic does not allow third party developers to offer claude.ai login or rate limits for their products". We read this as a ban on powering a product with a user's plan. Peeky has no login and uses none of your plan; it only displays the limits. The sentence could be read more widely.

**Running Claude Code from another program.** The legal page says "preinstalling or running Claude Code in your products or services (e.g. in hosted sandboxes or other agent infrastructure) requires agreeing to our Commercial Terms of Service". `claude -p` also counts as the Agent SDK, which is under those terms. Peeky is a free tool that starts the copy you installed. It doesn't include, install or host Claude Code. Anyone building a product on Peeky should read that page first.

**Names.** The Consumer Terms and [Trademark Guidelines](https://www.anthropic.com/legal/trademark-guidelines) limit the use of Anthropic's names without permission, and the legal page allows saying in plain text that a product runs Claude Code. OpenAI's [brand guidelines](https://openai.com/brand/) ask for a separate name and identity. Peeky has its own name and icon, and writes "Claude" and "Codex" only to say whose numbers you see. The menu bar shows the Claude and Codex logos in one color for the same reason. Anthropic's guidelines ask for approval before any use of its logos and don't allow color changes. Peeky has no such approval, so this use is not covered by them.

**"Data".** OpenAI's [Terms of Use](https://openai.com/policies/row-terms-of-use/) forbid to "automatically or programmatically extract data or Output". Your limits are data in the widest sense, but OpenAI documents this exact request for other programs.

Team, Enterprise and API customers have different agreements. Check yours.

If Anthropic or OpenAI objects to anything here, please [open an issue](https://github.com/hazy2go/peeky/issues) and it will be changed.
