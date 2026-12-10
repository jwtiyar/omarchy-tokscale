# Tokscale for Omarchy

Status bar widget for [Omarchy](https://omarchy.org) that tracks AI token usage and costs via [Tokscale](https://github.com/tokscale/tokscale).

Shows daily, weekly, monthly, or all-time token count and spend on the bar, with a popup dashboard and terminal TUI shortcut.

![Tokscale preview](preview.png)

## Features

- **Status bar pill:** Shows current token count and cost (e.g. `144.0M ($27.86)`).
- **Dashboard popup:** Left-click to inspect tokens, spend, cache rates, request counts, and breakdowns grouped by model or client application.
- **Time ranges:** Filter by today, this week, this month, or all time.
- **TUI shortcut:** Right-click to launch or focus `tokscale tui` in the terminal.
- **Optional automatic CLI updates:** Opt-in background checks (`autoUpdateCli`, disabled by default) can keep an existing `npm`/`pnpm`/`bun` global `tokscale` installation up to date.
- **IPC support:** Control data refreshes and popup state via Quickshell IPC.

## Requirements

- Omarchy shell (`quickshell`)
- `tokscale` CLI installed on PATH:
  ```bash
  npm install -g tokscale
  # or
  pnpm add -g tokscale
  ```

## Installation

**Manual setup required:** install the Tokscale CLI using one of the commands above before adding the widget. `omarchy plugin add` installs the widget files but does not install the CLI or run this repository's `install.sh`.

### Add the widget with the Omarchy CLI

```bash
omarchy plugin add https://github.com/jwtiyar/omarchy-tokscale.git --enable
```

Omarchy asks: `Place jwty.tokscale in which bar section?` (`right`, `center`, or `left`, defaulting to `right`), then enables and places the widget immediately.

If the CLI is missing, the bar shows `Tokscale setup required`. Click it to see the install command and use **Copy command**. Run the command in your terminal, then click ↻ or press `r` in the popup to refresh. The widget also retries automatically at its configured refresh interval.

### Script install

Clone the repository and run the install script:

```bash
git clone https://github.com/jwtiyar/omarchy-tokscale.git
cd omarchy-tokscale
./install.sh
```

The script validates the plugin, prompts you for bar placement (`right`, `center`, or `left`), and enables it.

### Manual install

Copy the files into your Omarchy plugin directory:

```bash
mkdir -p ~/.config/omarchy/plugins/jwty.tokscale
cp manifest.json BarWidget.qml status.sh open-tokscale.sh update-tokscale.sh ~/.config/omarchy/plugins/jwty.tokscale/
chmod +x ~/.config/omarchy/plugins/jwty.tokscale/*.sh
```

Enable and place the widget on your bar:

```bash
omarchy plugin enable jwty.tokscale --section right
```

Or add `"jwty.tokscale"` to `bar.layout` in `~/.config/omarchy/shell.json`.

### Remove the widget

```bash
omarchy plugin remove jwty.tokscale
```

This removes the widget. The separately installed Tokscale CLI and its data remain available.

### Changing bar placement

Move the widget between sections anytime:

```bash
omarchy plugin enable jwty.tokscale --section center
# or
omarchy plugin enable jwty.tokscale --section left
# or
omarchy plugin enable jwty.tokscale --section right
```

## Controls

| Action | Result |
| :--- | :--- |
| Left click bar pill | Toggle dashboard popup |
| Middle click bar pill | Refresh token data |
| Right click bar pill | Open or focus `tokscale tui` |
| Click ↻ in popup header | Refresh token data |
| Copy command in setup instructions | Copy `npm install -g tokscale` to the clipboard |
| Escape | Close dashboard popup |
| Enter / Space / `r` | Refresh token data |

## IPC commands

```bash
# Refresh data
qs -p ~/omarchy/shell ipc call jwty.tokscale refresh

# Toggle popup
qs -p ~/omarchy/shell ipc call jwty.tokscale toggle

# Set period ('today', 'week', 'month', 'all')
qs -p ~/omarchy/shell ipc call jwty.tokscale setPeriod week

# Set breakdown view ('models', 'apps')
qs -p ~/omarchy/shell ipc call jwty.tokscale setMode apps

# Open TUI
qs -p ~/omarchy/shell ipc call jwty.tokscale launch

# Check and apply Tokscale CLI update
qs -p ~/omarchy/shell ipc call jwty.tokscale updateCli
```

## Optional automatic CLI updates

Automatic CLI updates are **disabled by default** (`"autoUpdateCli": false`). No background network requests or package-manager commands run unless you opt in.

When enabled:

- `update-tokscale.sh` queries the fixed HTTPS endpoint `https://registry.npmjs.org/tokscale/latest` (10-second timeout, 256 KiB response limit) at most once every `updateCheckIntervalHours` hours (default `24`, range `1–168`).
- The last-check timestamp and lock file are stored under `${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-tokscale/`.
- Only existing global `npm`, `pnpm`, or `bun` installations are updated, pinned to the exact version confirmed from the npm registry (`npm install -g tokscale@<version>`, and the `pnpm`/`bun` equivalents). The installed version is verified against the confirmed one before an update is reported as successful. If `tokscale` is missing (manual setup is still required) or managed outside `npm`/`pnpm`/`bun`, no install or upgrade runs.

To enable background CLI updates in `~/.config/omarchy/shell.json`, add `"autoUpdateCli": true` to your `jwty.tokscale` widget entry:

```json
{
  "id": "jwty.tokscale",
  "autoUpdateCli": true,
  "updateCheckIntervalHours": 24
}
```

You can also trigger a one-time check manually via IPC:

```bash
qs -p ~/omarchy/shell ipc call jwty.tokscale updateCli
```

## Check the missing-CLI flow

Run `bash tests/check-setup.sh` on an Omarchy desktop. The check uses a temporary home and a fixture CLI to test the setup message, mouse and keyboard copying, and recovery after installation. It restores the clipboard and saves a log and screenshot under `/tmp/tokscale-setup-evidence.*`.

## Credits

- [Tokscale](https://github.com/tokscale/tokscale) for the CLI, data collection, and TUI.
- [Codeburn](https://github.com/getagentseal/codeburn) for design ideas and token tracking patterns.

## License

MIT © [jwty](https://github.com/jwtiyar)
