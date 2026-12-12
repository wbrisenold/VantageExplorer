Explorer.qml:971 low: the terminal guard now only claims Esc, Ctrl+C, Ctrl+Q and Return, so other shortcuts still reach the hidden list while the shell is open; that is deliberate and matches the ticket.
Explorer.qml:410 low: copy and cut from Recent now carry the row's full path, but the paste target is still the browsed folder, so a cut from Recent pastes into a different folder than the one on screen.
Explorer.qml:133 low: closeTab now refuses the last tab, but nothing tells the user why Ctrl+W did nothing.
