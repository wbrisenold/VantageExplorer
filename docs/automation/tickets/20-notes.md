# 20 Notes area

## What to build

- A notes overlay inside the panel, opened by the note button in the header or
  `Ctrl+Alt+N`, closed with the button, `Esc`, or the panel's own close.
- A plain text editor: select with the mouse, paste with the usual keys, wrap
  long lines, scroll when the text is long.
- The text lives at `~/.local/share/vantageexplorer/notes.txt` and is written
  600 ms after the last change, on close, and when the panel closes.
- `Ctrl+Enter` or the `copy all` button puts the whole text on the clipboard.
- The overlay is solid so the listing behind does not show through.

## Acceptance criteria

- Text typed in the notes is still there after a shell restart.
- The file holds exactly the typed text.
- `copy all` puts the same text on the clipboard.
- `./bin/tpl check` passes.
