$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$table = [System.IO.Path]::GetFullPath((Join-Path $here '..\JWDroid\Resources\StringsTable.swift'))
$text = [System.IO.File]::ReadAllText($table, (New-Object System.Text.UTF8Encoding($false)))

$seen = @{}
$dups = @()
foreach ($m in [regex]::Matches($text, '"([A-Za-z0-9_]+)":\s*\[')) {
    $key = $m.Groups[1].Value
    if ($seen.ContainsKey($key)) { $dups += $key } else { $seen[$key] = $true }
}

if ($dups.Count -eq 0) {
    Write-Output ("OK: " + $seen.Count + " unique keys, no duplicates")
} else {
    Write-Output ("DUPLICATES: " + ($dups -join ', '))
}
