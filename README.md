# windows-context-convert

Right-click a media file in Windows Explorer and pick `Convert to... > <format>`. Conversion happens in place (a new file is written next to the original) with no prompts.

The proof of concept ships one mapping: `.mp3 -> .wav`. Adding more conversions is a one-line edit to `scripts/conversions.json` followed by a re-run of `install.ps1`. ffmpeg handles the actual conversion, so any pair of formats ffmpeg supports will work.

## How it works

`install.ps1` writes per-extension cascading shell verbs to `HKCU\Software\Classes\SystemFileAssociations\<ext>\shell\ConvertTo`, with the submenu items declared via `ExtendedSubCommandsKey`. Each leaf verb invokes `scripts/convert.ps1`, which shells out to `ffmpeg` and writes the result alongside the source file. If a file with the target name already exists, a numeric suffix is appended (e.g. `song (1).wav`).

Because the entries are scoped to specific extensions, the `Convert to...` item only appears for files this project knows how to convert.

## Prerequisites

1. Windows 11 (works on 10 too).
2. ffmpeg on your `PATH`. The simplest path is winget:

   ```powershell
   winget install Gyan.FFmpeg
   ```

   Open a fresh terminal afterward so the updated `PATH` is picked up. Verify with `ffmpeg -version`.

## Install

From this folder, in PowerShell (no admin needed; the install is per-user):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

If you copied this folder over from WSL, run it from its final Windows location (e.g. `C:\Tools\windows-context-convert\`) so the registry entries reference a stable path.

## Use it

1. Open File Explorer.
2. Right-click an `.mp3` file. On Windows 11 the modern compact menu hides legacy shell verbs, so click `Show more options` (or press `Shift+F10` to open the legacy menu directly).
3. Hover `Convert to...` and click `WAV`. A `.wav` appears next to the original within a few seconds.

If the menu does not appear immediately, restart Explorer:

```powershell
Stop-Process -Name explorer -Force; Start-Process explorer
```

## Uninstall

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\uninstall.ps1
```

## Adding more conversions

Edit `scripts/conversions.json`. Structure is `{ "<sourceExt>": { "<targetExt>": { "label": "<menu label>" } } }`. Example:

```json
{
  ".mp3": {
    "wav":  { "label": "WAV" },
    "flac": { "label": "FLAC" },
    "ogg":  { "label": "OGG Vorbis" }
  },
  ".wav": {
    "mp3": { "label": "MP3" }
  },
  ".mp4": {
    "mp3": { "label": "MP3 (audio only)" },
    "mkv": { "label": "MKV" }
  }
}
```

Then re-run `install.ps1`. The installer wipes and rewrites only the keys it owns, so it is safe to run repeatedly.

## Limitations

The new Windows 11 context menu only surfaces extensions that ship as packaged MSIX apps implementing `IExplorerCommand`. Registry-based shell verbs (what this project uses) live in the `Show more options` flyout. That is intentional and the simplest install that needs no signing or packaging. If you want the entry directly in the modern menu you can disable the new menu globally with:

```powershell
reg add "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" /f /ve
Stop-Process -Name explorer -Force; Start-Process explorer
```

That makes Windows fall back to the legacy menu everywhere. Reverse it with `reg delete "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}" /f`.
