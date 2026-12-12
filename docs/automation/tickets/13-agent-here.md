# 13 Agent here

## What to build

Start an installed agent CLI in the folder on screen, in a real terminal
window. The panel terminal is line-based, so full-screen agents cannot run in
it.

- `Ctrl+Alt+A` opens the prompt with the first installed agent filled in.
- The scan runs a login shell over `claude`, `codex`, `freebuff`, `opencode`,
  `aider`, `gemini` and `cursor-agent`, with `~/.local/bin`, `~/.opencode/bin`
  and the Omarchy agent-account bin on `PATH`.
- Return starts `omarchy-launch-terminal --dir=<folder> <resolved path>`.
- A typed name that the scan did not find is started as-is, so the PATH in the
  new terminal decides.

## Acceptance criteria

- The prompt shows with the agent name filled in, in the folder on screen.
- The argv is the launcher, this folder and the resolved binary path.
- `opencode` resolves through `~/.opencode/bin`.
- `./bin/tpl check` passes.
