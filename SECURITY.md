# Security and privacy

open-punto-switcher sees every key you type: it has to, to know the last word. This is what it does with them.

- **Memory only.** The last 300 typed characters (to fix a word) and up to 4000 characters typed in one window since
  the last Enter (to recognise your own text in a terminal). Nothing typed or selected is written to disk.
- **Log.** `%LOCALAPPDATA%\open-punto-switcher\events.log` holds events only: lengths, direction (ru-RU->en-US), window
  class and process name. Never the text.
- **Clipboard.** A selection is converted through the clipboard; the previous content is put back, and the converted
  text is marked so that Windows clipboard history and clipboard managers skip it.
- **No network.** The code makes no network calls; you can check it: `lib/switcher.ahk` is about 640 lines.
- **Rights.** Installed for the current user, no administrator rights and no services. Under `AutoHotkey64_UIA.exe`
  (UI Access) it also works in windows run as administrator.

## Reporting a problem

Please report a vulnerability privately through GitHub: the repository's **Security** tab, **Report a
vulnerability**. Other bugs: an issue with the lines of `events.log` around the moment (they contain no text).

---

**Коротко по-русски.** Программа видит нажатия, иначе не узнать последнее слово, но держит в памяти только
недавнее, не пишет текст на диск и не обращается к сети. Уязвимость — через вкладку Security → Report a
vulnerability, остальное — issue со строками из `events.log`.
