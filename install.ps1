[CmdletBinding()]
param(
    [string]$ConfigPath,
    [string]$ConvertScript
)

$ErrorActionPreference = 'Stop'

# resolve script-relative defaults here (param-default evaluation can run
# before $PSScriptRoot is populated in some powershell hosts).
$scriptRoot = $PSScriptRoot
if (-not $scriptRoot) { $scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $scriptRoot) { $scriptRoot = (Get-Location).Path }

if (-not $ConfigPath)    { $ConfigPath    = Join-Path $scriptRoot 'scripts\conversions.json' }
if (-not $ConvertScript) { $ConvertScript = Join-Path $scriptRoot 'scripts\convert.ps1' }

if (-not (Test-Path -LiteralPath $ConfigPath))    { throw "config not found: $ConfigPath" }
if (-not (Test-Path -LiteralPath $ConvertScript)) { throw "convert script not found: $ConvertScript" }

$ConvertScript = (Resolve-Path -LiteralPath $ConvertScript).Path
$psExe         = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'

$config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json

foreach ($extProp in $config.PSObject.Properties) {
    $sourceExt = $extProp.Name      # e.g. ".mp3"
    $targets   = $extProp.Value

    # parent menu lives under SystemFileAssociations\<ext>\shell\ConvertTo
    $extKey       = "HKCU:\Software\Classes\SystemFileAssociations\$sourceExt\shell\ConvertTo"
    # ExtendedSubCommandsKey is resolved relative to HKEY_CLASSES_ROOT, so we
    # only store the leaf subkey name in the value, but create the actual key
    # under HKCU\Software\Classes (which is merged into HKCR per-user).
    $cmdsKeyHkcr  = "ConvertTo$sourceExt.commands"
    $cmdsKey      = "HKCU:\Software\Classes\$cmdsKeyHkcr"
    $cmdsShellKey = Join-Path $cmdsKey 'shell'

    # clean any prior install for this extension
    if (Test-Path $extKey)  { Remove-Item $extKey  -Recurse -Force }
    if (Test-Path $cmdsKey) { Remove-Item $cmdsKey -Recurse -Force }

    New-Item -Path $extKey -Force | Out-Null
    Set-ItemProperty -Path $extKey -Name 'MUIVerb'                 -Value 'Convert to...'
    Set-ItemProperty -Path $extKey -Name 'SubCommands'             -Value ''
    Set-ItemProperty -Path $extKey -Name 'ExtendedSubCommandsKey'  -Value $cmdsKeyHkcr

    New-Item -Path $cmdsShellKey -Force | Out-Null

    foreach ($targetProp in $targets.PSObject.Properties) {
        $targetExt = $targetProp.Name
        $label     = $targetProp.Value.label
        if (-not $label) { $label = $targetExt.ToUpper() }

        $verbKey    = Join-Path $cmdsShellKey $targetExt
        $commandKey = Join-Path $verbKey     'command'

        New-Item -Path $verbKey    -Force | Out-Null
        New-Item -Path $commandKey -Force | Out-Null

        Set-ItemProperty -Path $verbKey -Name 'MUIVerb' -Value $label

        $cmdLine = ('"{0}" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{1}" -InputPath "%1" -TargetExtension "{2}"' -f $psExe, $ConvertScript, $targetExt)
        Set-ItemProperty -Path $commandKey -Name '(default)' -Value $cmdLine
    }

    Write-Host "registered Convert to... for $sourceExt ($($targets.PSObject.Properties.Name -join ', '))"
}

Write-Host ""
Write-Host "done. on Windows 11 the entry appears under 'Show more options' (or Shift+F10). restart explorer.exe to ensure it shows up immediately."
