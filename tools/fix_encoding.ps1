$ErrorActionPreference = 'Stop'

# Windows PowerShell 5.1 reads .ps1 files without a BOM as ANSI, which breaks
# non-ASCII literals. Rewrite the scripts as UTF-8 with BOM.

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$utf8 = New-Object System.Text.UTF8Encoding($false)
$utf8Bom = New-Object System.Text.UTF8Encoding($true)

foreach ($name in @('gen_localization.ps1', 'check_keys.ps1', 'check_syntax.ps1')) {
    $path = Join-Path $here $name
    if (-not (Test-Path $path)) { continue }
    $text = [System.IO.File]::ReadAllText($path, $utf8)
    [System.IO.File]::WriteAllText($path, $text, $utf8Bom)
    Write-Output ("utf8-bom: " + $name)
}
