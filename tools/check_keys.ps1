$ErrorActionPreference = 'Stop'

# Lists localization keys used in Swift sources that are missing from StringsTable.swift.

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = [System.IO.Path]::GetFullPath((Join-Path $here '..\JWDroid'))
$tablePath = Join-Path $root 'Resources\StringsTable.swift'

$tableText = [System.IO.File]::ReadAllText($tablePath)
$known = @{}
foreach ($m in [regex]::Matches($tableText, '"([A-Za-z0-9_]+)":\s*\[')) {
    $known[$m.Groups[1].Value] = $true
}

$used = @{}
$files = Get-ChildItem -Path $root -Recurse -Filter *.swift
foreach ($file in $files) {
    $text = [System.IO.File]::ReadAllText($file.FullName)
    foreach ($m in [regex]::Matches($text, 'L\.(?:t|f)\("([A-Za-z0-9_]+)"')) {
        $used[$m.Groups[1].Value] = $file.Name
    }
}

$missing = @()
foreach ($key in ($used.Keys | Sort-Object)) {
    if (-not $known.ContainsKey($key)) { $missing += ("{0}  ({1})" -f $key, $used[$key]) }
}

Write-Output ("known keys: " + $known.Count)
Write-Output ("used keys: " + $used.Count)
if ($missing.Count -eq 0) {
    Write-Output "OK: every used key exists"
} else {
    Write-Output ("MISSING " + $missing.Count + ":")
    $missing | ForEach-Object { Write-Output ("  " + $_) }
}
