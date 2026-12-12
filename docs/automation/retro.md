Went well: the harness run showed the whole tab working in one pass: the prompt appeared, `cd` put the shell in the test folder, `pwd` printed that folder, `echo` printed its text, and the transcript had no escape bytes. The screenshot then showed the tab fits inside the panel, with the prompt bar focused, the item pill reading `shell` and the footer listing the terminal keys.

Went badly: I first built the terminal as a tmux session in a second window, and the user wanted it inside the panel. That whole layer was thrown away.

Cause: the request said "persistent terminal" and I chose the surface myself instead of asking whether it should be its own window or part of the panel.

Conversion: when a feature changes where the user sees the thing, ask for the surface before the code: here, "window or inside the panel" was one question with two lines of answer. Also, DataStreamParser is not creatable in QML; a StdioCollector with waitForEnd false is the streaming tool.

Conversion: turn the surface question into a written check at ticket time: the ticket names where the user sees the feature, window or inside the panel. The colour finding is now ticket 07 in `docs/automation/tickets/07-colour-in-the-terminal-tab.md`, and the escape stripper gets a check in the harness: the transcript must contain no `\u001b` byte.
