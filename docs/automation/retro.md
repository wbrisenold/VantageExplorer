Went well: the screenshot at the panel size showed the whole tab strip, the active tab and the terminal filling the body, and the same run showed the folder view keep its places, list and preview. The split-space bug was visible in one screenshot and its cause was one line: the terminal pane was a sibling of the body row, so the column layout gave half the space to an empty body.

Went badly: two screenshots were taken while the panel was closed, because `shell toggle` flips the state and I did not read it first. I also built the terminal as a section before asking what "tab" meant.

Cause: no state check before the capture, and no agreed surface for the feature.

Conversion: a check before every screenshot: read `shell call ... state` and only toggle when it is closed, which the `close_if_open` helper now does. The surface question is a doc rule in the ticket: a ticket that changes where the user sees a feature names the surface. Tab overflow is ticket 09.
