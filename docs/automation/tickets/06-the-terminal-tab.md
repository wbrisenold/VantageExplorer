# 06 The terminal tab

## What to build

A shell inside the panel that takes the place of the list and the preview, with
the prompt bar as its command line, a transcript with no escape codes, history
on `Up` and `Down`, `Ctrl+C` to interrupt and `Esc` to go back.

## Acceptance criteria

- A command typed in the bar shows its output in the panel.
- The shell starts in the open folder.
- Closing and reopening the tab keeps the same shell session.
- `./bin/tpl check` passes.

## Blocked by

- 05
