# open-punto-switcher

**Открытая альтернатива Punto Switcher для Windows.** Исправляет текст, набранный не в той раскладке (`ghbdtn` →
`привет`, `руддщ` → `hello`), по клавише **Pause** и сразу переключает раскладку. Английская раскладка в паре с любой
нелатинской: русской, украинской, белорусской, греческой, ивритом, арабской, грузинской и другими. Без
автопереключения, без сети, без записи набранного текста на диск. Работает в браузерах, мессенджерах, редакторах и терминалах (Windows Terminal).

![Строка, набранная в английской раскладке, выделяется Shift+Home и по Pause становится русским текстом](docs/demo.gif)

[![install](https://github.com/chasnoyt/open-punto-switcher/actions/workflows/install.yml/badge.svg)](https://github.com/chasnoyt/open-punto-switcher/actions/workflows/install.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Windows 10/11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6)
![AutoHotkey v2](https://img.shields.io/badge/AutoHotkey-v2-334455)

[English](#english) · [Установка](#установка) · [Вопросы](#вопросы)

## Почему open-punto-switcher

Набрали полфразы в английской раскладке вместо русской, украинской или греческой (или наоборот) — Pause, и текст перепечатан в правильной
раскладке, каретка в его конце, раскладка переключена: можно печатать дальше.

- **Нативная.** Таблицы перевода строятся из раскладок, установленных в самой Windows (`ToUnicodeEx` по каждой
  клавише), поэтому любая установленная раскладка переводится правильно: русская, украинская, болгарская, сербская,
  казахская, греческая, иврит, арабская, персидская, грузинская, армянская, хинди, тайская. Раскладка переключается
  штатным сообщением Windows, вставка идёт через системный буфер обмена с пометкой «не сохранять в историю».
  Работает и в окнах, запущенных от администратора (UI Access), и в терминалах.
- **Лёгкая и быстрая.** Около 840 строк кода, около 3,5 МБ памяти; исправление делается на месте, без сети и без
  фоновой обработки всего набранного — только по нажатию Pause.
- **Открытая.** Лицензия MIT, весь код можно прочитать за вечер. Тесты, включая живой прогон в тестовом окне, —
  в `tests\`.
- **Безопасная.** Сетевых обращений нет. Набранный текст не пишется на диск, в журнале только события (длина,
  направление, имя процесса). В памяти — только недавно набранное (300 символов, в терминале до 4000 после
последнего Enter). Ничего не меняется само:
  автопереключения и ложных срабатываний нет.

## Что делает

- **Pause сразу после набора** заменяет последнее слово на месте (`ghbdtn` → `привет`) и переключает раскладку.
  Повторный Pause возвращает всё как было.
- **Pause после перемещения каретки** (мышь, стрелки) исправляет выделенный текст. Программа копирует выделение,
  вставляет исправленный текст, оставляет каретку в его конце и переключает раскладку. Повторный Pause сразу после этого
  возвращает текст как был (для одной строки). Прежнее содержимое буфера обмена восстанавливается, а исправленный
  текст помечен так, что история буфера Windows его не сохраняет.
- **Терминалы** (Windows Terminal, консоль Windows, mintty, PuTTY, ConEmu):
  - собственное выделение терминала исправляется на месте, если это конец только что набранного текста;
  - выделение мышью в строке ввода claude-code в полноэкранном режиме заменяется на месте, если весь выделенный текст
    набран в этом окне после последнего Enter (экспериментально: режим держится на поведении claude-code — клавиша
    Delete удаляет выделение в строке ввода);
  - в остальных случаях исправленный текст кладётся в буфер обмена, рядом с курсором всплывает подсказка, а раскладка
    переключается на язык исправленного текста.
- **Раскладки.** Одна латинская (английская, если установлена) и все установленные нелатинские. Текст в нелатинской
  раскладке переводится в латинскую. Латинский текст — в ту нелатинскую, на которой печатали последней: при английской,
  русской и украинской слово уйдёт в ту из двух, которой вы пользуетесь. Для выделения раскладка угадывается по
  буквам: `привіт` — украинская, `съешь` — русская; общие буквы решает раскладка окна.

## Установка

Нужны Windows 10/11 x64, а также две раскладки: латинская (английская) и нелатинская (русская, украинская,
греческая…). AutoHotkey v2 инсталлятор поставит сам.

**Одной командой.** Нажмите Win+R, введите `powershell` и вставьте строку:

```powershell
powershell -ExecutionPolicy Bypass -c "irm https://raw.githubusercontent.com/chasnoyt/open-punto-switcher/main/get.ps1 | iex"
```

[`get.ps1`](get.ps1) скачивает архив с GitHub во временную папку, запускает из него `install.ps1` и удаляет
временную папку. Та же строка обновляет программу.

**Без командной строки.** Скачайте [ZIP](https://github.com/chasnoyt/open-punto-switcher/archive/refs/heads/main.zip),
распакуйте и дважды щёлкните `install.cmd`. Если Windows спросит про файл из интернета — «Запустить».

**Через git:**

```powershell
git clone https://github.com/chasnoyt/open-punto-switcher
cd open-punto-switcher
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

`install.ps1` делает следующее:

1. Ищет AutoHotkey v2. Если его нет, предлагает поставить через `winget` и один раз запрашивает права администратора.
   Только при установке от администратора в Program Files появляется `AutoHotkey64_UIA.exe` (UI Access), без
   которого программа не видит окна, запущенные от администратора.
2. Запускает тесты, заодно проверяя, что установлены латинская и нелатинская раскладки.
3. Копирует программу в `%LOCALAPPDATA%\Programs\open-punto-switcher`.
4. Кладёт ярлык супервизора в папку «Автозагрузка» текущего пользователя. Службы и права администратора для этого не
   нужны.
5. Запускает программу и ждёт в её журнале строки о старте.

Параметры: `-Autostart None` (без ярлыка), `-InstallAutoHotkey` (ставить AutoHotkey без вопроса), `-NoStart`,
`-InstallDir <папка>`.

Если работает Punto Switcher, его нужно закрыть и выключить его автозапуск: обе программы реагируют на Pause.

## Как она держится запущенной

`supervisor.ahk` — небольшой «демон». Его запускает ярлык в автозагрузке, а он сам запускает
`open-punto-switcher.ahk` и следит за ним по коду выхода:

| Код выхода | Что значит | Что делает супервизор |
|---|---|---|
| 0 | закрыли намеренно: пункт Exit в трее, `uninstall.ps1` или замена новой копией | выходит сам; программа выключена до следующего входа в Windows |
| 2 | нет пары «латинская + нелатинская раскладка» | пробует раз в минуту: раскладку могут добавить позже |
| другой | сбой | перезапускает через 1, 2, 4 … 60 с; после 10 минут нормальной работы отсчёт задержки начинается заново |

Остановить до следующего входа можно пунктом Exit в меню значка в трее. Убрать насовсем — через `uninstall.ps1`.
Если удобнее свой планировщик, устанавливайте с `-Autostart None` и запускайте любым способом
`AutoHotkey64.exe "%LOCALAPPDATA%\Programs\open-punto-switcher\supervisor.ahk"`.

## Обновление и удаление

Обновление: та же строка с `get.ps1` (или `git pull` и снова `install.ps1`). Файлы заменятся, работающая копия
перезапустится.

Удаление:

```powershell
powershell -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\open-punto-switcher\uninstall.ps1"
```

Скрипт убирает ярлык, останавливает супервизор и программу и удаляет только те файлы, которые положил инсталлятор.
Журналы остаются; чтобы удалить и их, добавьте `-RemoveLogs`.

## Журналы и приватность

Журналы лежат в `%LOCALAPPDATA%\open-punto-switcher`:

- `events.log` — события программы: длины, направление (`ru-RU->en-US`), класс окна и имя процесса;
- `supervisor.log` — запуски и перезапуски.

Набранный и выделенный текст в журналы не пишется. В памяти программа держит последние 300 набранных символов
(для исправления слова) и до 4000 символов, набранных в одном окне после последнего Enter (чтобы узнать в терминале
собственный текст). На диск они не попадают. Сетевых обращений нет. Подробнее и как сообщить о проблеме —
[SECURITY.md](SECURITY.md).

## Тесты

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1            # таблицы раскладок и логика буфера
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1 -Mode layouts # на минуту подгружает 14 раскладок и проверяет каждую
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1 -Mode uia  # чтение выделения Windows Terminal через UI Automation
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1 -Mode live # печатает в своё тестовое окно; запущенную программу сначала закрыть
```

## Известные ограничения

- Окна, запущенные от администратора, обрабатываются только под `AutoHotkey64_UIA.exe`.
- Windows Terminal может замирать на несколько секунд при любом переключении раскладки, в том числе через Alt+Shift.
  Это поведение самого терминала: программа после исправления тоже переключает раскладку.
- Слово отслеживается, пока каретка не двигалась. После клика, стрелок, Home и End работает только исправление
  выделения.
- Китайский, японский и корейский вводятся через IME, клавиши у них латинские: такие раскладки программа считает
  латинскими и не исправляет.
- Латинская раскладка одна: при английской и немецкой исправление идёт через английскую.

## Устройство

```
open-punto-switcher.ahk   точка входа: горячая клавиша, журнал, перезапуск под UI Access
lib\switcher.ahk          таблицы раскладок (из самих раскладок через ToUnicodeEx), буфер нажатий, исправление
supervisor.ahk            «демон»: держит программу запущенной
install.ps1, uninstall.ps1  установка и удаление; install.cmd — то же двойным щелчком, get.ps1 — одной командой
lib\ahk.ps1               поиск AutoHotkey и запуск тестов (общий для скриптов PowerShell)
tests\                    test.ahk, test-target.ahk, run-tests.ps1
docs\demo.gif             демо для этой страницы
```

## Вопросы

**Как исправить текст, набранный не в той раскладке?** Нажать Pause сразу после слова — исправится последнее слово.
Для фразы — выделить её и нажать Pause.

**Чем отличается от Punto Switcher?** Здесь нет автопереключения, словарей и сети: только исправление по Pause.
Код открыт, программа ставится в папку пользователя без прав администратора (кроме установки самого AutoHotkey).

**Работает ли в терминале (Windows Terminal, консоль)?** Да: собственное выделение терминала исправляется на месте,
если это конец только что набранного, иначе исправленный текст кладётся в буфер обмена.

**Это не кейлоггер?** Программа видит нажатия, иначе не узнать последнее слово, но держит в памяти только недавнее,
не пишет текст на диск и не обращается к сети — это проверяется по коду.

**Есть ли версия для macOS или Linux?** Нет, только Windows 10/11.

**Другие языки: украинский, белорусский, греческий, иврит?** Да, любая нелатинская раскладка Windows в паре с
латинской. Проверены украинская, белорусская, болгарская, сербская, казахская, греческая, иврит, арабская, персидская,
грузинская, армянская, хинди и тайская (`tests\run-tests.ps1 -Mode layouts`).

## English

**Open source Punto Switcher alternative for Windows: a wrong keyboard layout fixer.** Typed `ghbdtn` instead of
`привет`? Press **Pause**: the last word (or the selected text) is retyped in the right layout, the caret is left at
its end, and the keyboard layout is switched so you can keep typing. English (or another Latin layout) paired with
any non-Latin layout: Russian, Ukrainian, Belarusian, Bulgarian, Serbian, Kazakh, Greek, Hebrew, Arabic, Persian,
Georgian, Armenian, Hindi, Thai (demo at the top of this page).

- Native: conversion tables are built from the layouts installed in Windows (`ToUnicodeEx`), the layout is switched
  with the standard Windows message, works in elevated windows (UI Access) and terminals.
- Lightweight: about 840 lines of AutoHotkey v2, about 3.5 MB of memory, acts only when Pause is pressed.
- Open: MIT license, tests included.
- Private: no network access, nothing typed is written to disk (the log holds events only), no auto-switching.

Install (Windows 10/11 x64, a Latin and a non-Latin keyboard layout), one line in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -c "irm https://raw.githubusercontent.com/chasnoyt/open-punto-switcher/main/get.ps1 | iex"
```

Or download the [ZIP](https://github.com/chasnoyt/open-punto-switcher/archive/refs/heads/main.zip), unpack it and
double-click `install.cmd`, or `git clone` and run `install.ps1`.

The installer offers to install AutoHotkey v2 through winget, runs the tests, copies the program to
`%LOCALAPPDATA%\Programs\open-punto-switcher` and adds a Startup shortcut. Uninstall:
`powershell -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\open-punto-switcher\uninstall.ps1"`.

## Участие

Ошибки и пожелания — в [issues](https://github.com/chasnoyt/open-punto-switcher/issues) (шаблон подскажет, какие строки
журнала приложить). Устройство кода, команды тестов и правила для правок — в [AGENTS.md](AGENTS.md), история версий —
в [CHANGELOG.md](CHANGELOG.md). Если программа пригодилась, поставьте звезду: так её проще найти другим.

## Лицензия

MIT, см. [LICENSE](LICENSE). Punto Switcher — продукт Яндекса; этот проект с Яндексом не связан.
