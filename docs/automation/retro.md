Went well: one harness run proved the deep search (a name three folders down found with its path and its fullPath) and the free space (`6.0G`), and one desktop run proved the terminal claim end to end: the window opened with class `omaexplorer-terminal`, killing its client left the session alive with the marker in its scrollback, and the next press attached the same session in the same folder.

Went badly: the first close test used `hyprctl dispatch closewindow address:0x...` and did nothing, so the "after close" line showed the window still there and the "attached again" line proved nothing. I only trusted the test after I killed the tmux client instead.

Cause: a dispatch whose syntax differs between Hyprland versions, checked only by its exit status, which was zero.

Conversion: for a window lifecycle claim, act on the process that owns the window (here the tmux client) and print the observable state before and after, not just the command's status.
