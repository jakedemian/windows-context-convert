[CmdletBinding()]
param(
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'

$scriptRoot = $PSScriptRoot
if (-not $scriptRoot) { $scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $scriptRoot) { $scriptRoot = (Get-Location).Path }

if (-not $ConfigPath) { $ConfigPath = Join-Path $scriptRoot 'scripts\conversions.json' }

if (-not (Test-Path -LiteralPath $ConfigPath)) { throw "config not found: $ConfigPath" }

$config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json

foreach ($extProp in $config.PSObject.Properties) {
    $sourceExt = $extProp.Name
    $extKey    = "HKCU:\Software\Classes\SystemFileAssociations\$sourceExt\shell\ConvertTo"
    $cmdsKey   = "HKCU:\Software\Classes\ConvertTo$sourceExt.commands"

    if (Test-Path $extKey)  { Remove-Item $extKey  -Recurse -Force; Write-Host "removed $extKey" }
    if (Test-Path $cmdsKey) { Remove-Item $cmdsKey -Recurse -Force; Write-Host "removed $cmdsKey" }
}

Write-Host ""
Write-Host "done. restart explorer.exe to clear the menu cache if entries still appear."
