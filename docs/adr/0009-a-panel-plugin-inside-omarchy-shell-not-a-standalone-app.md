# A panel plugin inside omarchy-shell, not a standalone app

Context: The user wants an explorer that matches the desktop and works on the
first pass. Omarchy runs the whole desktop as one long-lived Quickshell
process, and the palette, spacing, fonts and hotkeys already reach plugins.

Decision: Vantage Explorer ships as a third-party plugin of kind `panel`, written
in QML, with no daemon, no second binary and no package.

Consequences: The theme, spacing and motion come free, and install is one
`omarchy plugin add`. The cost is that the plugin shares the shell process and
its crash surface, so it must stay small, load lazily, and keep slow work off
the UI thread. Distribution is a public git repo, not a system package.
