# Nearspan — the app (Flutter)

The client's interface for Windows and Android in the ProAnima Brand look: the dark Graphite palette with the Nearspan accent (`lib/theme/`). All networking lives in the core (`../core`); the app talks to it over the local API on 127.0.0.1, with the port and the token from an access file: on Windows the user's own `%ProgramData%\Nearspan\access\<SID>.json` (the installed service), else `<state>\api.json` (a development core, Android, Apple). On Windows the tray icon is drawn by the runner (`windows/runner/flutter_window.cpp`) and fed by `lib/core/tray.dart`.

## Build and tests

```powershell
$env:PATH = "D:\Tools\flutter\bin;$env:PATH"
flutter analyze
flutter test --exclude-tags screenshots   # the quick suite; a plain `flutter test` adds the checks below (minutes)
flutter build windows --release
```

Every screen and state at ten window widths (320 px to the default window), at 100, 130 and 200 % text and in every language of the app, with the real Windows fonts; it fails on any overflow. Each language is a file of its own in `test/layout_sweep/`, so the languages run side by side; `windows_test.dart` there opens the app's windows (dialogs, menus, full-screen pages) the same way. CI leaves it out (tag `sweep`: on a runner it takes longer than the job may), so run it before every release:

```powershell
flutter test test/layout_sweep
```

Flutter's tests run as Android on every computer, and Windows sizes buttons and lists differently. A test that checks the layout of a computer window says so with `variant: variantAt(width)` (`test/platforms.dart`).

Screenshots of every screen in all eleven languages with the real Windows fonts (for checking the layout by eye, C11):

```powershell
flutter test --tags screenshots test/screenshots
# output: build/screenshots/*.png
```

## Running with the core in development

```powershell
..\build\nearspan-core.exe run --state $env:LOCALAPPDATA\Nearspan\state
.\build\windows\x64\runner\Release\nearspan.exe
```

The state folder and the port can be overridden with `NEARSPAN_STATE` and `NEARSPAN_CORE_PORT`. With `NEARSPAN_STATE` set the window is a development one: it runs next to the installed app's window instead of bringing that one to the front.

## Languages

`lib/l10n/app_*.arb`: ru (template), en, de, fr, es, pt, zh, ja, ko, hi, ar. `flutter gen-l10n` writes untranslated strings to `build/untranslated_messages.json`; the file must be `{}`. A native speaker proofreads the languages other than ru and en before a release. Strings shared with the studio's other apps come from ProAnima Brand and are changed there first.
