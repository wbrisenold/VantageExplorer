Explorer.qml:675 medium: colours come from Commons.Color and Style only, but a theme switch while the panel is open was not tested; the bindings should retint and that is unproven.
docs/automation/tickets/01-working-explorer-panel.md:11 medium: the ticket planned Listing.qml, Places.qml, Tabs.qml, Preview.qml, Search.qml, Actions.qml and OpenWith.qml; the ship is one Explorer.qml plus model/Browse.js. Behaviour is complete, the file split is not.
Explorer.qml:425 low: only /run/media and /media paths become removable places; no drive was attached, so the mount row, its label and the unplug refresh are untested.
Explorer.qml:821 low: size and date columns drop out below a width threshold and the name elides in the middle below it; seen in a screenshot, not measured.
Explorer.qml:173 low: the video poster reuses one /tmp/vantageexplorer-thumb.png so nothing accumulates, but two panels would overwrite each other's poster.
