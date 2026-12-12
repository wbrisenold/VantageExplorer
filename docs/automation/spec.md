# Spec: OmaExplorer

A floating file explorer `panel` plugin for Omarchy, written in QML. Settled in
Grill: see `docs/automation/grill-summary.md` and
`docs/adr/0009-a-panel-plugin-inside-omarchy-shell-not-a-standalone-app.md`.

## Problem

An Omarchy user who works with files all day has three shapes available:
Folio/Nautilus, which ignores the theme; a fullscreen search overlay such as
`crmne.files`; or a separate app such as Omafiles or Flea. Neither shape keeps
a browsable folder beside the work. A developer wants the folder of last week's
AI project, and a photographer wants to move photos off a card into a project
folder, with a preview. OmaExplorer adds the missing shape: a floating panel
that stays open, lists real directories and removable drives, previews files in
place, and does the file actions in the active theme.

## Objectives

1. One keyboard-first file browser as a shell plugin of kind `panel`.
2. Browse folders and removable drives; act on files in place.
3. Preview images, video posters and text inside the panel.
4. Find by name in the folder, and by content with `rg`.
5. Keep folders in tabs, with a places sidebar.
6. Follow the active theme through `Commons.Color` and `Style`, live.

## Stories

- As a developer, I press my hotkey, the panel opens at the folder I left, I
  type three letters, and Enter opens the project folder.
- As a developer, I keep `~/src` and `~/ai` in two tabs and move a model folder
  between them.
- As a photographer, I pick the camera card under Places, see each photo in the
  preview pane, select ten, and copy them into `~/Pictures/shoot-12`.
- As any user, I switch theme and the open panel retints without a restart.
- As any user, I delete a file and find it in the trash, not gone.

## Requirements

### Shape

- `manifest.json`: `schemaVersion: 1`, id `wbrisenold.omaexplorer`, name
  `OmaExplorer`, `kinds: ["panel"]`, `entryPoints: {"panel": "Explorer.qml"}`
  and `keepLoaded: true`. The id never starts with `omarchy.`.
- `Explorer.qml` is the panel entry. It is an `Item` with
  `property bool opened`, `function open(payloadJson)` and `function close()`,
  and it owns its own window, as `omarchy.osd` does.
- The window is a right-edge floating panel, 620 logical pixels wide, full
  height minus the gaps out. It takes exclusive keyboard focus while open and
  closes on `Escape`.
- `omarchy plugin validate .` passes.

### Browse

- Listing of one directory: folders first, then files, each sorted by name with
  a natural compare. Each row shows a type glyph, the name, the size and the
  modified time.
- Hidden entries are hidden by default, toggled by `.`.
- The listing runs in a `Process`, never on the UI thread, and a busy state
  shows while it loads.
- `Enter` opens the selected folder, or opens the selected file with the system
  handler. `Backspace` goes to the parent folder.
- `j`/`k`, `Down`/`Up`, `Home`/`End` move the cursor; the mouse gives the same
  actions and no more.

### Places and tabs

- Places: home, downloads, pictures, the Omarchy project folder if it exists,
  and every mounted filesystem from `/proc/self/mounts` that is not a system
  mount. A removable drive under `/run/media/<user>/<label>` is marked as such.
- `Tab` moves focus between Places, the listing and the preview. `Ctrl+T` opens
  the selected folder in a new tab, `Ctrl+W` closes the tab, `Ctrl+Tab` and
  `Ctrl+PageDown` switch tabs.
- Tabs keep their own folder, cursor and filter for the life of the shell
  process.

### Preview

- Images render with `Image` at panel width.
- Video shows a poster frame made by `ffmpegthumbnailer` into a temporary file
  when the binary exists.
- Text, code and markdown show the first 200 lines as plain text.
- Anything else shows a card with the name, size, MIME type and modified time.
- There is no preview work for a folder; it shows the entry count instead.

### Search

- `/` focuses a query field that filters the current folder by name as you type.
  `Enter` on the only match opens it; `Escape` clears the query.
- `Ctrl+F` switches to content search: `rg -l --no-messages -F -- <query>
  <folder>`, limited to 200 results and cancellable. The panel states when `rg`
  is missing (`which rg` fails) instead of failing silently.

### File actions

- `Ctrl+Shift+N` creates a folder, `F2` renames, `Ctrl+C` copies to a pending
  clipboard, `Ctrl+X` cuts, `Ctrl+V` pastes into the current folder, `Delete`
  moves to the trash with `gio trash`.
- A move across filesystems is a copy, then a remove of each source entry only
  after its copy exits 0. A failed copy removes the partial destination and
  leaves the source in place. No action ever overwrites without a confirm step.
- A running action shows its name and a result line; the listing refreshes when
  it ends.
- The panel writes only under the folder the user is in and the destination the
  user picks. It never writes under `$OMARCHY_PATH`.

### Open with

- `Ctrl+O` lists the `.desktop` entries under `/usr/share/applications` and
  `~/.local/share/applications` whose `MimeType` includes the file's MIME type
  from `file --mime-type -b`, and opens the chosen one with
  `gio launch <desktop-file> <path>`.

### Install and docs

- `README.md` gives the install command
  (`omarchy plugin add <repo> --enable --yes`), the toggle command
  (`omarchy-shell shell toggle wbrisenold.omaexplorer`) and the exact Hyprland
  binding line to add by hand. The plugin never edits the user's bindings.
- The repository keeps `LICENSE` (MIT) and a short `AGENTS.md` pointer.

## Constraints

- Runs inside the long-lived `omarchy-shell` Quickshell process, unsandboxed,
  behind the third-party facade. A QML error can take down the bar, so files
  stay small and every `Process` has a bounded timeout.
- Omarchy Quattro 4.6, Qt 6.12: `import qs.Commons as Commons`, palette only
  through `Commons.Color`, metrics only through `Style`, borders through
  `Border`. No hard-coded colour anywhere.
- QML plus the tools the system already has: `find`, `file`, `rg`, `gio`,
  `ffmpegthumbnailer`, `xdg-open`. No new package, no daemon, no network.
- Existing tools stay untouched: Folio, `crmne.files`, Omafiles, Flea and the
  current `Super + Shift + F` binding.
- The quality gate is `./bin/tpl check`. Verification uses
  `omarchy-shell shell rescanPlugins` and a summon; a shell restart is not part
  of the flow.

## Acceptance criteria

1. `omarchy plugin validate .` exits 0 at the repository root.
2. `omarchy-shell shell toggle wbrisenold.omaexplorer` shows the panel; a
   second call hides it; `omarchy-shell shell call wbrisenold.omaexplorer
   state` answers `open` or `closed`.
3. The shell log has no QML error after the summon.
4. A folder with 500 entries lists in under 200 ms on this machine.
5. A theme switch retints the open panel without a restart.
6. Preview shows a JPEG, an MP4 poster and a text file.
7. Copy of 10 files into a new folder reports progress and a result.
8. `gio trash` on a test file puts it in the trash and the listing drops it.
9. Content search finds a known string in a test tree, and says `rg` is missing
   when it is absent.
10. A mounted drive under `/run/media` appears under Places and lists.
11. `./bin/tpl check` passes.

## Exclusions

- SFTP, SMB, WebDAV, cloud drives, archive browsing.
- Batch rename, compression, checksums, git status, AI actions.
- Replacing the default file manager, `xdg-open` wiring, file dialogs.
- Unmounting, formatting, mounting; drive management stays with `udisksctl`.
- Drag and drop out of the panel.
- macOS, Windows, a system package, an AUR recipe, a marketplace listing.

## Risks

- Unsandboxed code in the shell. Mitigation: small QML files, a bounded
  `Process` per action, and a load test through the shell before the review.
- Data loss in copy and move. Mitigation: copy first, remove the source only on
  exit 0, never overwrite without a confirm, and one test per path.
- A slow card or a hung mount freezes the panel. Mitigation: every listing and
  action is asynchronous, with a visible busy state and a timeout.
- The niche is crowded: `crmne.files` browses folders too. Mitigation: the
  panel shape and the live theme are the difference; if the panel shape is not
  better, stop and use the existing tool.
- A 560-pixel panel can be too narrow for a wide photo grid. Mitigation: the
  preview is a single item, not a grid, and the width is one setting.

## Domain references

- [Glossary](../../GLOSSARY.md)
- [ADR 0001: standalone template not a fork](../adr/0001-standalone-template-not-a-fork.md)
- [ADR 0002: home repo with child repos](../adr/0002-home-repo-with-child-repos.md)
- [ADR 0003: context mode as context engine](../adr/0003-context-mode-as-context-engine.md)
- [ADR 0004: public template full scaffold](../adr/0004-public-template-full-scaffold.md)
- [ADR 0005: research first grill and unblock chain](../adr/0005-research-first-grill-and-unblock-chain.md)
- [ADR 0006: pilot role selection](../adr/0006-pilot-role-selection.md)
- [ADR 0007: agency gate and roster source](../adr/0007-agency-gate-and-roster-source.md)
- [ADR 0008: harness detection and setup](../adr/0008-harness-detection-and-setup.md)
- [ADR 0009: a panel plugin inside omarchy shell not a standalone app](../adr/0009-a-panel-plugin-inside-omarchy-shell-not-a-standalone-app.md)
