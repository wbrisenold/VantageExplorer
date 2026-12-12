Explorer.qml:263 medium: the drag move took the target name from the row label, so a Recent row (a relative path) would land in a nested folder of the same shape; fixed to take the name from the source path, and the fix was not tried with a real pointer.
Explorer.qml:354 low: New folder and paste still acted on the last folder while Recent was shown; both now refuse with a status line, and the refusal was not pressed by key.
BarWidget.qml:9 low: the bar icon calls bar.shell.toggle and owns no state, but the click itself was never pressed; only the same toggle was run from the CLI.
model/recent.py:64 low: the walk budget is time based, so a slow disk can return fewer than 80 rows; measured at 0.15 s once on this machine.
Explorer.qml:672 medium: a theme switch while the panel is open is still unproven; the round-1 finding stands.
