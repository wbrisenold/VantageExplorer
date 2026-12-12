Explorer.qml:1446 medium: the tab strip does not scroll or shrink past its minimum, so many folder tabs push the Terminal tab and the plus button out of the panel; ticket 09 records the fix.
Explorer.qml:104 low: openTab does not check for a folder that is already open, so the plus button can add a second tab on the same folder.
Explorer.qml:119 low: the last tab cannot be closed, and the close button only shows on the active tab or on hover, so a single-tab panel looks like it has no close action.
Explorer.qml:1937 low: the terminal keeps its folder from the first open, so switching folder tabs and coming back attaches a shell that is still in the old folder.
