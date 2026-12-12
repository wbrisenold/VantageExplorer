# 07 Colour in the terminal tab

## What to build

Keep the ANSI colour runs in the terminal transcript instead of stripping them,
and draw them with `Commons.Color` tokens only, so an error line and a
directory read as in a real terminal and still follow the theme.

## Acceptance criteria

- `ls --color=always` shows directories in the theme accent.
- A failed command shows its message in the theme error colour.
- No literal escape bytes appear on screen.
- `./bin/tpl check` passes.

## Blocked by

- 06
