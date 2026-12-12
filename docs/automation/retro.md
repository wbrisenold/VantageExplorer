Went well: the key-leak cause was clear from the code, and the handler test showed Return is accepted while the tab stays. The trash and copy fix is one call to `rowPath` in each place, and the audit found it before a user lost a file.

Went badly: I shipped a three-line bug fix with a blanket key guard that killed every shortcut in the terminal tab, and I did not type a real command to catch the original leak before shipping.

Cause: no end-to-end typing test, and the guard was written as a catch-all instead of the one key that leaked.

Conversion: a check in the harness for every key the card handles while the terminal is open: Return, a letter, Ctrl+W and Esc, each asserting the terminal state after it. This is recorded in ticket 10's acceptance list, and the doc rule stands: one guard per key that leaks, never a blanket accept.
