[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$TargetExtension
)

$ErrorActionPreference = 'Stop'

function Show-ErrorDialog([string]$message) {
    try {
        Add-Type -AssemblyName PresentationFramework -ErrorAction Stop
        [System.Windows.MessageBox]::Show($message, 'Convert to...', 'OK', 'Error') | Out-Null
    } catch {
        # if even the dialog fails, write to a log next to this script
        $log = Join-Path $PSScriptRoot 'convert-error.log'
        "$([datetime]::Now.ToString('s'))  $message" | Out-File -FilePath $log -Append -Encoding utf8
    }
}

try {
    if (-not (Test-Path -LiteralPath $InputPath)) {
        throw "input file not found: $InputPath"
    }

    $ffmpeg = Get-Command ffmpeg.exe -ErrorAction SilentlyContinue
    if (-not $ffmpeg) {
        throw "ffmpeg.exe was not found on PATH. install ffmpeg and ensure it is on the system PATH, then retry."
    }

    $inputItem = Get-Item -LiteralPath $InputPath
    $dir = $inputItem.DirectoryName
    $base = [System.IO.Path]::GetFileNameWithoutExtension($inputItem.Name)
    $targetExt = $TargetExtension.TrimStart('.').ToLower()

    # pick a non-colliding output path: "name.ext", then "name (1).ext", etc.
    $output = Join-Path $dir "$base.$targetExt"
    $i = 1
    while (Test-Path -LiteralPath $output) {
        $output = Join-Path $dir "$base ($i).$targetExt"
        $i++
    }

    $ffmpegArgs = @(
        '-hide_banner',
        '-loglevel', 'error',
        '-nostdin',
        '-n',
        '-i', $InputPath,
        $output
    )

    $proc = Start-Process -FilePath $ffmpeg.Source -ArgumentList $ffmpegArgs `
        -NoNewWindow -PassThru -Wait `
        -RedirectStandardError (Join-Path $env:TEMP 'convert-to-ffmpeg.err')

    if ($proc.ExitCode -ne 0) {
        $err = ''
        $errFile = Join-Path $env:TEMP 'convert-to-ffmpeg.err'
        if (Test-Path -LiteralPath $errFile) {
            $err = (Get-Content -LiteralPath $errFile -Raw).Trim()
        }
        throw "ffmpeg exited with code $($proc.ExitCode).`n$err"
    }
} catch {
    Show-ErrorDialog $_.Exception.Message
    exit 1
}
