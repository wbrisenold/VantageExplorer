Went well: the harness answered every case the ticket named in one round: a folder written on close, the same folder restored by a second process (the restart case), a deleted folder falling back to home, a payload path still winning, and two tabs coming back with the right active one.

Went badly: the first stale-path run looked wrong (it opened a subfolder with one row), and I nearly wrote that down as a bug. It was a race: the previous harness process was still alive and wrote the shared out.json after the new run read it. Re-running with the home, session path and tab list in the dump showed the real result.

Cause: one shared output file for several short-lived processes, with no wait for the process to exit.

Conversion: give each harness run its own output file, or wait for the process to exit before reading, because a killed timer does not prove the process is gone. Also put the values the check depends on into the dump, not only the one value under test.
