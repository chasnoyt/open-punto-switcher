# Changelog

## 1.0.0

- Pause fixes the last word typed in the wrong layout and switches the layout; Pause again turns it back.
- Layouts: a Latin one (English first) and every non-Latin one installed (Russian, Ukrainian, Belarusian, Bulgarian,
  Serbian, Kazakh, Greek, Hebrew, Arabic, Persian, Georgian, Armenian, Hindi, Thai checked by the `layouts` test
  mode). Latin text goes to the non-Latin layout typed in last; a selection is matched by its letters.
- Pause with a selection converts it in place, leaves the caret at its end and switches the layout; Pause again
  turns it back (one line).
- Terminals: the terminal's own selection is fixed in place when it ends what was just typed; claude-code prompt
  selection in full-screen mode (experimental); otherwise the fixed text goes to the clipboard and the layout
  switches.
- The layout switch is checked and retried on the top-level window; a failure is logged.
- Supervisor keeps the script running; installer for the current user, uninstaller, tests (logic, UI Automation,
  live).
