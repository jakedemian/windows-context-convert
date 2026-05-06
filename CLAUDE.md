# windows-context-convert

A small Windows 11 utility that adds a cascading `Convert to...` entry to the
Explorer right-click menu for media files, driven by a JSON config and ffmpeg.

## Architecture

There are three moving parts and they are deliberately decoupled:

1. **`scripts/conversions.json`** — the single source of truth for which source
   extensions get a menu and which target formats appear in the submenu. Shape:
   `{ "<sourceExt>": { "<targetExt>": { "label": "<menu label>" } } }`.
2. **`install.ps1` / `uninstall.ps1`** — read the JSON and write/remove
   per-extension cascading shell verbs in the user registry. They never touch
   keys they did not create.
3. **`scripts/convert.ps1`** — invoked by Explorer for a specific
   `(InputPath, TargetExtension)` pair. Calls ffmpeg, picks a non-colliding
   output name, surfaces errors via a `MessageBox`. Pure runtime; knows nothing
   about the registry layout or the JSON config.

Adding a new conversion should only require editing `conversions.json` and
re-running `install.ps1`. Do not hardcode formats anywhere else.

## Registry layout owned by this project

All under `HKCU` (per-user, no admin needed):

- `HKCU\Software\Classes\SystemFileAssociations\<ext>\shell\ConvertTo` — the
  parent `Convert to...` verb. Uses `ExtendedSubCommandsKey` to point at the
  submenu container.
- `HKCU\Software\Classes\ConvertTo<ext>.commands\shell\<targetExt>\command` —
  one leaf verb per target format, whose default value is the powershell
  command line that runs `convert.ps1`.

Two non-obvious details that have already bitten us:

- `ExtendedSubCommandsKey` is resolved relative to **`HKEY_CLASSES_ROOT`**, not
  `HKCU`. The value stored in the registry is just the leaf name
  (`ConvertTo.mp3.commands`), even though we create the actual key under
  `HKCU\Software\Classes\` (which `HKCR` merges in).
- `$PSScriptRoot` can be empty when evaluated inside `param()` defaults under
  some powershell hosts, so both install/uninstall resolve the script directory
  in the body using a `$PSScriptRoot` -> `$MyInvocation.MyCommand.Path` ->
  `Get-Location` fallback chain. Don't move the resolution back into the param
  block.

## Windows 11 context menu caveat

Registry-based shell verbs do **not** appear in the new Windows 11 compact
context menu. They live in `Show more options` (or `Shift+F10`). Putting them
in the modern menu requires shipping a packaged MSIX with an
`IExplorerCommand` implementation, which is intentionally out of scope. Don't
spend time chasing this unless the user explicitly asks for it.

## Constraints when working on this

- **ffmpeg is a hard runtime dependency.** Don't reimplement format conversion
  in PowerShell; just shell out. Detect missing ffmpeg and surface a clear
  error via the existing `Show-ErrorDialog` path.
- **The install bakes absolute paths into the registry.** If `convert.ps1`
  moves, the user has to re-run `install.ps1`. The README says this; keep it
  true.
- **No Windows from this dev environment.** The repo lives in WSL but the code
  only runs on Windows. You cannot test changes locally — verify the
  PowerShell logic by reading carefully and rely on the user to run it.
- **`install.ps1` must be idempotent.** It already wipes its own keys before
  writing. Preserve that property when adding features; users will run it
  repeatedly as they edit the JSON.
- **No prompts during conversion.** The product promise is "click the menu
  item, get the converted file, no UI." Only show a dialog on failure.
