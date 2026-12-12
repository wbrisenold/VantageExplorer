Went well: the isolated 'qs -p' harness was the right call. It drove the component's own key handler and input methods with no keyboard access to the desktop, and it found the real bugs fast (paste clash confirm, move removing the source, the shared confirm prompt). Building it took less time than one blind screenshot round would have.

Went badly: verification started only after the whole panel was written, so the first load failures (module paths, PanelWindow vs OverlayWindow, IPC seams that answered 'unknown') cost several shell restarts. The shell's plugin loader also swallows QML errors behind its own broken error reporter, so a stale compile looked like a working plugin.

Cause: I treated 'it compiles in my head' as enough and wrote 1000 lines before the first run.

Conversion: for a QML or shell plugin, first make one throwaway harness that creates the entry point and prints a line of state, and grow the panel inside it. Keep the entry point small enough that a harness can create it without the host. Also check the host's own log line for the plugin path after every restart, because a silent loader is not a passing loader.
