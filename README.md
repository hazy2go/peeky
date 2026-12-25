<p align="center"><img src="assets/icon.png" width="128" alt="Peeky icon"></p>
<h1 align="center">Peeky</h1>
<p align="center">Your Claude and Codex plan limits in the macOS menu bar.</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/panel-dark.png">
    <img src="assets/panel-light.png" width="320" alt="Peeky panel with usage bars and reset times for Claude and Codex">
  </picture>
</p>

<p align="center"><sub>Example numbers.</sub></p>

## What it does

- Shows every limit your plan reports: 5 hours, week, and limits for single models.
- Shows when each limit resets, as a countdown and as a local time.
- Shows Codex free resets with their expiry date, Codex credits, and whether Claude usage credits are on.
- Keeps the fullest limit of each tool in the menu bar. It turns orange at 75% and red at 90%.
- **Sync now** button, plus automatic sync every 15, 30 or 60 minutes, or off.
- Keeps the last numbers and tells you when a sync fails.

## How it gets the numbers

Peeky runs the official tools you already installed and signed in to, and reads their answer.

| Tool | What Peeky runs | Cost |
|---|---|---|
| Claude Code | [`/usage`](https://code.claude.com/docs/en/costs#using-the-%2Fusage-command) in [non-interactive mode](https://code.claude.com/docs/en/headless), then the [structured usage report](https://code.claude.com/docs/en/agent-sdk/typescript#sdkusagereport) | 0 tokens |
| Codex | `account/rateLimits/read` on Codex's own [app-server](https://github.com/openai/codex/blob/main/codex-rs/app-server/README.md) | No model request |

It never:

- reads your logins, tokens, cookies or Keychain
- calls a private web API or scrapes a website
- opens a network connection itself; Claude Code and Codex contact their own services
- sends a prompt to a model
- collects analytics

[docs/TERMS.md](docs/TERMS.md) goes through the relevant terms, including what they leave open.

## Install

You need macOS 14 or later and at least one of [Claude Code](https://code.claude.com/docs/en/setup) or [Codex](https://github.com/openai/codex), signed in with your plan.

```sh
curl -fsSL https://raw.githubusercontent.com/hazy2go/peeky/main/install.sh | sh
```

The [script](install.sh) downloads the latest release, checks its SHA-256 and signature, copies Peeky to Applications and opens it.

**By hand:** download the zip from [Releases](https://github.com/hazy2go/peeky/releases/latest) and move Peeky to Applications. Peeky is not notarized by Apple, so macOS blocks the first start. Allow it under System Settings > Privacy & Security > Open Anyway.

**From source:** with Apple's Command Line Tools installed:

```sh
git clone https://github.com/hazy2go/peeky.git
cd peeky
./build.sh install
```

**Check a download:** releases are built by GitHub Actions from the public code and carry a build attestation.

```sh
gh attestation verify Peeky-*.zip --repo hazy2go/peeky
```

**Uninstall:** turn off **Start at login** in Peeky's settings, quit it, and move it from Applications to the Trash.

## Good to know

- Limits belong to your account, so two Macs with the same account show the same numbers.
- Peeky looks for the tools in `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`. If there is more than one copy, it uses the newest.
- Claude's report needs a plan login. With only an API key there are no plan limits to show.
- Anthropic marks its report format as experimental, so an update to Claude Code can break the Claude card until Peeky is updated.
- You can sync again 30 seconds after the last sync. After failed syncs, the automatic wait doubles, up to 8 times your setting.
- The Intel build is made on every release but has not been tested on an Intel Mac.

For a text version, run `/Applications/Peeky.app/Contents/MacOS/peeky --print`.

## Development

```sh
swift test     # needs Xcode
./build.sh     # builds build/Peeky.app
```

`Sources/PeekyCore` runs the tools and reads their answers. `Sources/Peeky` is the menu bar app. There are no third-party packages.

## License

[MIT](LICENSE). Peeky is an independent project. It is not made, endorsed or supported by Anthropic or OpenAI. Claude and Codex are names of their respective owners.
