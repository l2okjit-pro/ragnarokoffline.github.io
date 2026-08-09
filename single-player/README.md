# HOKADIW Ragnarok Offline Single Player Helper

Optional helper scripts for the `RO_PreRenewal` pack documented by this repository.

This helper does **not** contain Ragnarok Online game files, GRF files, rAthena binaries, MariaDB/Laragon, or Gravity assets. It only automates launching, diagnostics, and a reversible single-player rate preset.

## Folder layout

Copy the contents of this `single-player` folder into the root of your existing `RO_PreRenewal` folder so the final layout looks like this:

```text
RO_PreRenewal/
├─ START_RO.bat
├─ STOP_RO.bat
├─ CHECK_RO.bat
├─ SET_SINGLEPLAYER_RATES.bat
├─ RESTORE_ORIGINAL_RATES.bat
├─ CREATE_DESKTOP_SHORTCUT.bat
├─ tools/
│  └─ HOKADIW-RO.ps1
├─ 1_Database/
│  └─ laragon.exe
├─ 2_Server/
│  └─ runserver.bat
└─ 3_Client/
   └─ Ragnarok.exe
```

## What each file does

- `START_RO.bat` — starts Laragon, starts rAthena, waits for local login/char/map ports, then launches `Ragnarok.exe`.
- `STOP_RO.bat` — stops Ragnarok and the three rAthena server processes. Laragon is intentionally left running so it does not kill unrelated local database/web work.
- `CHECK_RO.bat` — checks required files, processes, and ports `6900`, `6121`, and `5121`.
- `SET_SINGLEPLAYER_RATES.bat` — interactively sets Base EXP, Job EXP, normal drop, and card drop multipliers in `2_Server/conf/import/battle_conf.txt` and creates a timestamped backup first.
- `RESTORE_ORIGINAL_RATES.bat` — removes only the helper-generated rate block.
- `CREATE_DESKTOP_SHORTCUT.bat` — creates a `Ragnarok Offline` desktop shortcut pointing to `START_RO.bat`.

## First run

1. Finish the normal pack installation first.
2. Run `3_Client/opensetup.exe` once and configure graphics/resolution.
3. Copy this helper into the `RO_PreRenewal` root.
4. Run `CHECK_RO.bat`.
5. Run `START_RO.bat`.
6. Create a private account through FluxCP at `http://localhost` while Laragon is running, or use an account already configured in the pack.

## Recommended single-player preset

Run `SET_SINGLEPLAYER_RATES.bat` and press Enter to accept these defaults:

- Base EXP: `10x`
- Job EXP: `10x`
- Normal drops: `3x`
- Card drops: `5x`
- Multi-level-up: enabled

Restart rAthena after changing rates.

## Safety / reversibility

The rate tool writes only inside the marked block:

```text
// ===== HOKADIW SINGLE PLAYER BEGIN =====
...
// ===== HOKADIW SINGLE PLAYER END =====
```

A timestamped backup of `battle_conf.txt` is made before each rate change. `RESTORE_ORIGINAL_RATES.bat` removes only that marked block and leaves the rest of the pack configuration intact.

The helper does not modify Windows Firewall, antivirus exclusions, registry settings, client executables, GRF files, or rAthena binaries.

## Notes

The launcher expects the pack's normal Windows layout and default rAthena ports:

- Login: `6900`
- Char: `6121`
- Map: `5121`

If `START_RO.bat` stops before opening the client, run `CHECK_RO.bat` and inspect the login/char/map server windows for the underlying error.
