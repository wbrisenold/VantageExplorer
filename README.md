# OmaExplorer

A floating file explorer panel for the Omarchy desktop. Browse folders and
removable drives, preview files, search by name or content, and copy, move,
rename or trash them, in the active Omarchy theme.

It is a shell plugin of kind `panel`: QML inside `omarchy-shell`, no daemon, no
second binary, no package of its own.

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

## Open it from a hotkey

Add one line to your own bindings and pick a key that is free:

```conf
bind = SUPER, E, exec, omarchy-shell shell toggle wbrisenold.omaexplorer '{}'
```

The plugin never edits your bindings. To start in a folder, pass a path:

```bash
omarchy-shell shell toggle wbrisenold.omaexplorer '{"path":"/home/you/Downloads"}'
```

## Keys

| Key | Action |
| --- | --- |
| `j` / `k`, arrows | Move the cursor |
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
