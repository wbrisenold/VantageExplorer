# OmaExplorer

A floating file explorer panel for the Omarchy desktop. Browse folders and
removable drives, preview files, search by name or content, and copy, move,
rename or trash them, in the active Omarchy theme.

It is a shell plugin of kind `panel`, with a `bar-widget` entry for its bar
icon: QML inside `omarchy-shell`, no daemon, no second binary, no package of
its own. The panel is a layer-shell surface, so it floats over tiled windows
and reserves no space: opening it never moves or resizes them.

- **Repository:** <https://github.com/wbrisenold/OmaExplorer>
- **Licence:** MIT. The engineering layer this repo carries is documented in
  [AGENTS.md](AGENTS.md).

## Install

```bash
omarchy plugin add https://github.com/wbrisenold/OmaExplorer.git --enable --yes
```

Then open it:

```bash
omarchy-shell shell toggle wbrisenold.omaexplorer '{}'
```

`omarchy plugin remove wbrisenold.omaexplorer` removes it again.

## Open it from the bar

Put the folder icon on the bar once:

```bash
omarchy bar put wbrisenold.omaexplorer --after omarchy.agents
```

Click the icon to toggle the panel. `omarchy bar move wbrisenold.omaexplorer`
moves it to another section or position. The panel takes the keyboard only
after you click it, so the window behind it keeps working while it is open.

## Open it from a hotkey

Add one line to your own bindings and pick a key that is free:

```conf
bind = SUPER, E, exec, omarchy-shell shell toggle wbrisenold.omaexplorer '{}'
```

The plugin never edits your bindings. To start in a folder, pass a path:

```bash
omarchy-shell shell toggle wbrisenold.omaexplorer '{"path":"/home/you/Downloads"}'
```

## Drag a file

Press a row and move it onto a folder row or onto a place. The file moves
there, and an existing file with the same name is never overwritten: the move
stops and the status line says so. Dropping a folder into itself is refused.

The drag works inside the panel. Wayland does not let a layer-shell surface
hand a file to another application, so you cannot drag a file from the panel
into an app window.

## Recent

The first row of the Places column is `Recent`. It lists files and folders
opened in any app, plus what changed under your home folder in the last week,
newest first. Click a folder there to walk into it, or a file to open it.

Open the panel straight on it from a key:

```bash
omarchy-shell shell toggle wbrisenold.omaexplorer '{"mode":"recent"}'
```

A shell helper builds the list: `model/recent.py`. It reads the desktop's own
`recently-used.xbel` and walks your home folder to depth three with a two
second budget, so a very large home folder cannot stall the panel.

## Terminal and path

| Key | Action |
| --- | --- |
| `Ctrl+Shift+T` | Open a terminal in the folder on screen |
| `Ctrl+Shift+C` | Copy the full path of the selected file, folder or place |

The terminal icon and the copy icon in the header do the same two things. The
path goes to the Wayland clipboard with `wl-copy`.

## Pin a file or a folder

| Key | Action |
| --- | --- |
| `Ctrl+P` | Pin the selected file or folder, or unpin the pinned place under the cursor |
| `Ctrl+Shift+P` | Pin or unpin the folder that is open |

Pinned items lead the Places list with a star. Click one to open it. Pins are
kept in `~/.local/share/omaexplorer/pins.json`, so they survive a shell restart
and a plugin update.

## Size

The panel is a 560 by 560 box in the top right corner, over your tiled
windows, and it reserves no space. Press `p` to hide the preview column and
give the file list more room.

## Keys

| Key | Action |
| --- | --- |
| `j` / `k`, arrows | Move the cursor |
| `q` / `Esc` | Close the panel |
| `Enter` | Open the folder, or the file with the system handler |
| `Backspace` | Go to the parent folder |
| `/` | Filter the folder by name |
| `Ctrl+F` | Search the folder content with `rg` |
| `Tab` | Move between Places and the listing |
| `Ctrl+T` / `Ctrl+W` | Open a folder in a tab, close the tab |
| `Ctrl+Tab` | Next tab |
| `Ctrl+C` / `Ctrl+X` / `Ctrl+V` | Copy, cut, paste |
| `Delete` | Move to the trash |
| `Ctrl+Shift+N` | New folder |
| `F2` | Rename |
| `Ctrl+O` | Open with a chosen app |
| `Ctrl+P` / `Ctrl+Shift+P` | Pin the selection / pin the open folder |
| `Ctrl+Shift+T` / `Ctrl+Shift+C` | Terminal here / copy path |
| Drag a row | Move the file into the folder or place under the pointer |
| `.` | Show hidden files |
| `s` | Cycle the sort: name, size, time |
| `p` | Toggle the preview pane |
| `q` / `Escape` | Close the panel |

The mouse gives the same actions and no more.

## What it does not do

- No SFTP, SMB, cloud drives or archive browsing.
- No unmount or format; the Places list shows mounted drives only.
- No replacement for the default file manager or the desktop file dialogs.
- One panel window on the focused screen.

Files are copied first and removed after a successful copy, so a failed move
leaves the source in place. Nothing is overwritten without a confirm step.
`Delete` uses `gio trash`; a filesystem with no trash support (for example
`/tmp`) reports the failure in the status line.

## Check it locally

```bash
omarchy plugin validate .
./bin/tpl check
```

To try a working copy without a clone, place this folder at
`~/.config/omarchy/plugins/wbrisenold.omaexplorer`, run
`omarchy-shell shell rescanPlugins`, then toggle it. A shell restart picks up a
changed entry point; saving a file reloads the rest.

## Working on this repo

The plugin is three files: `manifest.json`, `Explorer.qml` and
`model/Browse.js`. Everything else is the engineering layer: agent
instructions in [AGENTS.md](AGENTS.md), the quality gate above, and the
[Pilot](docs/agents/pilot.md) that owns setup, spec, tickets, implementation
and review.

Large tool output goes through Context Mode, one command, documented in
[docs/agents/context-mode.md](docs/agents/context-mode.md) and run as
`./bin/tpl context`.

## Credits and support

This repository adapts engineering ideas from
[Freebuff](https://github.com/CodebuffAI/freebuff), including its agents,
docs, evals, runtime and tmux helpers. The Codebuff SDK informed the extra
adapter contract. Freebuff and the SDK are Apache-2.0, Copyright CodebuffAI.
The 26 Matt Pocock skills are MIT, Ponytail is MIT and Caveman is Apache-2.0.
The four essential skill hooks adapt the MIT
[claude-code-infrastructure-showcase](https://github.com/diet103/claude-code-infrastructure-showcase).
The optional agency-agents adapter is MIT, Copyright (c) 2025 AgentLand
Contributors.
No upstream Freebuff files are vendored; the tmux helper adapts the
bracketed-paste sequence. Context Mode is Elastic-2.0 and is installed by the
user, never vendored. The full credit and licence
record is in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

Freebuff is free and ad-funded. On 2026-12-10 it had no official donation page.
Official support paths are the [optional paid plans](https://freebuff.com/plans),
[advertising that funds free access](https://freebuff.com/advertisers), and
the [Discord community](https://discord.gg/yXG3w7wxfs). Do not use an
unofficial donation link.
