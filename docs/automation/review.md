Explorer.qml:621 medium: the saved session holds paths only, so a reopened folder starts at the top with no cursor, filter or scroll; that matches the spec exclusion and was seen in the harness.
Explorer.qml:609 low: every tab switch, open and close writes the whole session file; a burst of tab changes writes it several times with no debounce.
Explorer.qml:649 low: only the active tab's path is checked with test -d, so a second restored tab that was deleted still opens as an empty listing when selected.
Explorer.qml:850 low: a payload path replaces the first tab's folder, and the previous folder is lost on the next save; that is how open() already worked, now with persistence attached.
