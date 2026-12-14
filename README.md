# AI Term

A drop-down terminal for [DMS](https://github.com/duxlabs-dev/dux-shell), drawn by the shell
itself — no separate terminal emulator. It runs Claude Code by default; any other program
can be set instead (Codex, OpenCode, a shell, `htop`…).

![AI Term](screenshot.png)

## Features

- Slides in from the top or bottom edge of the focused monitor and keeps the program
  running while hidden; after the program exits, the next toggle starts it again.
- Terminal colors from the DMS theme (the 16-color terminal palette DMS generates),
  updated when the theme changes.
- The same distance from the bar and dock as DMS popouts, the DMS shadow, an optional
  border in the DMS window-border colors that follows keyboard focus.
- Takes the keyboard when shown or clicked and gives it back when another window is clicked.
- Resizable by dragging its edges; the size is remembered. Font zoom keys.
- Title bar with the title the program sets (Claude Code: task name and progress).

## Requirements

- DMS 2.1 or newer.
- `qmltermwidget` for Qt 6 — the terminal widget (DMS has no terminal of its own).
  Arch: `pacman -S qmltermwidget`.
- The program to run, by default Claude Code
  (`claude`).
- `env` (coreutils) starts the program; `find` (findutils) removes old color-scheme files.

## Installation

```sh
git clone https://github.com/ultherego/dms-ai-term ~/.config/dms/plugins/aiTerm
```

Enable it in DMS → Settings → Plugins, then bind a key to toggle it on the focused monitor:

- niri: `Mod+Shift+T { spawn "dms" "ipc" "call" "plugins" "toggle" "aiTerm"; }`
- Hyprland: `bind = SUPER SHIFT, T, exec, dms ipc call plugins toggle aiTerm`
- Sway: `bindsym $mod+Shift+t exec dms ipc call plugins toggle aiTerm`

Optional, for terminal colors from the DMS theme: run `setup.sh` once (see Colors).

Tested on niri. The plugin uses only compositor-independent parts of DMS (a layer-shell
window, `CompositorService` for the focused monitor), so it should also work on Hyprland,
Sway, Scroll, Miracle WM and MangoWC, where DMS reports the focused monitor; reports are
welcome. On other compositors it opens on the first monitor.

## Keys in the window

- Shift+Enter — new line in the prompt: ESC+CR for Claude Code, Ctrl+J (LF) for other
  programs (in a shell it runs the line like Enter). The widget has no kitty keyboard
  protocol, so Shift+Enter cannot be sent as such.
- Ctrl+Shift+C / Ctrl+Shift+V — copy / paste.
- Ctrl+= (or Ctrl++) / Ctrl+- / Ctrl+0 — font size up / down / default.

## Settings

DMS → Settings → Plugins → AI Term:

- Command — program and arguments, split on spaces (no shell). Empty: `claude`.
  `~/.local/bin` (where the Claude Code installer puts `claude`) is searched before `PATH`.
- Continue the last conversation (`claude -c`) — only for `claude`.
- Background opacity, font (empty: the system monospace font, fontconfig `monospace`),
  font size.
- Position — top or bottom of the screen.
- Distance from the bar and dock — by default the gap DMS gives plugin popouts (bar
  settings → popup gaps, of the bar on that edge or the primary bar). A bar and a dock that
  is not auto-hidden reserve space, so the compositor keeps the window clear of them.
  Or a custom value.
- Border — off by default; DMS theme colors (accent with keyboard focus, outline without)
  and width.
- Shadow — on by default; also needs DMS elevation and popout shadows on.
- Restore defaults (also the window size; the command and continuing are kept).

## Colors

The plugin writes the DMS terminal palette (`Theme.dank16` — the 16 colors DMS also
writes for kitty, ghostty, foot… — with the theme background and text) as a Konsole
color scheme, rebuilt on every theme change. QMLTermWidget reads color schemes only from
`<QML import path>/QMLTermWidget/color-schemes`, so the DMS process needs the plugin's
directory (`$XDG_STATE_HOME/ai-term/qml`, default `~/.local/state/ai-term/qml`) in
`QML_IMPORT_PATH`. `setup.sh` creates the directory and:

- if DMS runs as `dms.service` (systemd): adds a drop-in to the unit — then `dms restart`;
- otherwise prints the line for the compositor config (niri `environment`, Hyprland
  `env`) — then log out and in.

Without it the terminal uses a built-in scheme (`WhiteOnBlack`, or `BlackOnWhite` in light
mode); the window background still comes from DMS. The settings page shows which is used.
Undo: `./setup.sh --undo`.

## What it runs and stores

- Runs the configured program through `env` with `TERM=xterm-256color`,
  `COLORTERM=truecolor` and `~/.local/bin` in front of `PATH`, in the home directory.
- Runs `find` to delete its own outdated `Dms-*.colorscheme` files.
- Writes only its color scheme to `$XDG_STATE_HOME/ai-term/qml/`, its settings through
  DMS, and the window size in the DMS plugin state.
- `setup.sh` (optional, run by you) also writes `~/.config/systemd/user/dms.service.d/ai-term.conf`.
- No network access of its own; what the program you run does is up to that program.

## Notes

- Do not run zellij or tmux inside: they capture shortcuts the widget cannot encode.
- A color-key shader removes the scheme's background from cells, so the background color
  and opacity come from the window. Shader rebuild (Qt 6 Shader Tools):
  `qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o shaders/colorkey.frag.qsb shaders/colorkey.frag`
- The shadow is drawn by the plugin: a compositor layer shadow would outline the whole
  full-width layer surface.

## AI assistance

Most of the code was written with Claude Code and reviewed and tested by the author.

## License

MIT — see [LICENSE](LICENSE).
