# 21 Tab close by mouse, and the agent in the terminal tab

## What was wrong

- The tab's own click area was declared after the row that holds the `×`, so it
  sat on top and took every click. The `×` only ever selected the tab.
- With the terminal tab open, `Ctrl+Alt+A` set the prompt to agents mode, but
  `submitInput` tested terminal mode first. The agent name went down the
  line-based shell and the full-screen program could not draw.

## What to build

- The row that holds `×` sits above the tab's click area (`z: 2`).
- A click in the right 26 px of any tab closes it, whichever area receives it,
  for folder and terminal tabs.
- Agents mode is checked before terminal mode in `submitInput`.
- An agent name typed in the terminal tab (`claude`, `codex`, `freebuff`,
  `opencode`, `aider`, `gemini`, `cursor-agent`) opens a real terminal window in
  that session's folder, and the line-based shell never sees it.

## Acceptance criteria

- A click on `×` closes the tab instead of selecting it.
- `Ctrl+Alt+A` then Enter from the terminal tab starts a terminal window.
- Typing `codex` in the terminal tab opens a terminal window and leaves the
  shell output alone.
- `./bin/tpl check` passes.
