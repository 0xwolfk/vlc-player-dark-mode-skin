# vlc-dark-fusion

Turns VLC's Windows Qt interface fully dark — including the menu bar and list
headers, which VLC's own "Enable Dark Mode" option leaves white — using two
native settings. No skin, no theme engine, no binary patching, no VLC source
touched. Two lines, both reversible with one script.

## Why this exists

VLC 3.0.22+ added a real "Enable Dark Mode" preference
(`Tools ▸ Preferences ▸ All ▸ Interface ▸ Main interfaces ▸ Qt`), which sets
a dark `QPalette`. It works for most of the window — but the menu bar and
list/column headers are drawn by Windows' native visual-style renderer, which
ignores `QPalette` entirely. Turning that preference on alone leaves you with
a mostly-dark app and a white strip across the top.

The fix is to also force Qt's `Fusion` style, which paints every widget from
the palette instead of deferring to the OS theme. Qt doesn't expose that as
a VLC preference, but it reads it from a standard environment variable.

## What it does

1. **`qt-dark-palette=1`** in `%APPDATA%\vlc\vlcrc` — VLC's native dark mode.
2. **`QT_STYLE_OVERRIDE=Fusion`** — a user-level (no admin) environment
   variable that forces the Fusion Qt style application-wide, so the menu bar
   and headers respect the dark palette too.

That's it. No files are added inside VLC's install directory, no shortcuts
are changed, no registry keys beyond the one env var.

## Install

```powershell
git clone <this-repo-url>
cd vlc-dark-fusion
powershell -ExecutionPolicy Bypass -File install.ps1
```

Requirements: Windows, VLC 3.0.22 or newer. The script checks your installed
version and tells you if it's too old.

It will:
- back up your `vlcrc` before touching it (timestamped, next to the original)
- ask before closing VLC if it's currently running (editing `vlcrc` while VLC
  is open gets silently overwritten when VLC exits)
- ask before restarting Explorer so the change applies immediately, instead
  of waiting for your next login

## Uninstall / killswitch

```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

Restores `vlcrc` from the backup `install.ps1` made, and removes the
`QT_STYLE_OVERRIDE` env var. Safe to run any time, even if you're not sure
what state things are in.

## Contrast

Checked against WCAG using the actual rendered pixel colors, not assumed
values:

| Region | Contrast |
|---|---|
| Title bar | 16.3:1 |
| Menu bar | 16.1:1 |
| Sidebar | 16.1:1 |
| Selected row (blue highlight) | 8.1:1 |
| Column headers | 14.7:1 |

WCAG AA needs 4.5:1, AAA needs 7:1 — all of the above clear AAA.

## Known limitation

The **currently-playing row** in the playlist pane does not use the normal
blue selection highlight — VLC draws it with a separate, lighter gray
background that white text sits on poorly (~2.5:1, fails AA). This is not
fixable through configuration:

- Qt would normally let you fix this with a custom stylesheet
  (`-stylesheet path.qss`), but VLC's own command-line parser rejects that
  flag before Qt ever sees it (`unknown option or missing mandatory argument
  '-s'`) — confirmed by testing.
- No `vlcrc` key, `.ini` setting, or environment variable reaches this
  specific element.
- Fixing it for real would require patching or recompiling VLC's Qt plugin,
  which is out of scope for a config-only tool like this one — and would
  break on every VLC update.

If you want this fixed properly, it belongs in a bug report against VLC
itself (Qt Fusion's default "inactive highlight" gray leaking through with
white text baked on top, under a dark palette). Not filed yet — feel free to
open one against [VideoLAN's bug tracker](https://code.videolan.org/videolan/vlc/-/issues)
and link it here.

## Side effect worth knowing

`QT_STYLE_OVERRIDE` is a Qt-wide setting for your Windows user account, not
something VLC can scope to itself — Qt doesn't support per-app environment
variables without a launcher wrapper. Any other Qt-based app you run (e.g.
Telegram Desktop, OBS, KeePassXC, qBittorrent) will also render with the
Fusion style after installing this. It's purely cosmetic (widget rendering
only) and reverts along with everything else if you run `uninstall.ps1`.

## Safety model

- `install.ps1` never touches VLC's own install directory or binaries.
- Every change is either a config file (backed up first) or a per-user
  environment variable (`HKCU`, not `HKLM` — no admin rights needed, no
  system-wide effect).
- `uninstall.ps1` is the single killswitch — run it and you're back to
  stock VLC.
