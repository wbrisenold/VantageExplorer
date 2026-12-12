Explorer.qml:529 low: the startup cd line shows twice before the first prompt, because the pty echoes the write before the shell draws its prompt.
Explorer.qml:544 medium: no ANSI colour, so a coloured prompt or ls --color comes out plain and a red error looks like any other line.
Explorer.qml:1139 medium: a full-screen app started in the tab writes cursor moves that the stripper turns into noise, and the noise stays until the app exits.
Explorer.qml:1139 low: the collector keeps the whole output while the transcript is capped at 60 000 characters, so a long session still grows the buffer.
Explorer.qml:561 low: the history and the shell live in memory only, so a plugin reload loses both.
Explorer.qml:561 low: Ctrl+C in the prompt is taken as an interrupt, so the usual copy shortcut does not work on the input line while the tab is open.
