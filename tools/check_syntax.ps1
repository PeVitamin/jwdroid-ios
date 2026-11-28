$ErrorActionPreference = 'Stop'

# No Swift compiler on Windows: this only catches unbalanced delimiters and
# unterminated string literals, which are the most common copy/paste breakages.

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = [System.IO.Path]::GetFullPath((Join-Path $here '..\JWDroid'))

$problems = 0

foreach ($file in (Get-ChildItem -Path $root -Recurse -Filter *.swift)) {
    $text = [System.IO.File]::ReadAllText($file.FullName)

    $braces = 0; $parens = 0; $brackets = 0
    $inString = $false; $inLineComment = $false; $inBlockComment = $false
    $escaped = $false
    $line = 1

    for ($i = 0; $i -lt $text.Length; $i++) {
        $c = $text[$i]
        $next = if ($i + 1 -lt $text.Length) { $text[$i + 1] } else { [char]0 }

        if ($c -eq "`n") { $line++; $inLineComment = $false; continue }

        if ($inLineComment) { continue }
        if ($inBlockComment) {
            if ($c -eq '*' -and $next -eq '/') { $inBlockComment = $false; $i++ }
            continue
        }
        if (-not $inString -and $c -eq '/' -and $next -eq '/') { $inLineComment = $true; $i++; continue }
        if (-not $inString -and $c -eq '/' -and $next -eq '*') { $inBlockComment = $true; $i++; continue }

        if ($inString) {
            if ($escaped) { $escaped = $false; continue }
            if ($c -eq '\') { $escaped = $true; continue }
            if ($c -eq '"') { $inString = $false }
            continue
        }

        if ($c -eq '"') { $inString = $true; continue }
        if ($c -eq '{') { $braces++ }
        if ($c -eq '}') { $braces-- }
        if ($c -eq '(') { $parens++ }
        if ($c -eq ')') { $parens-- }
        if ($c -eq '[') { $brackets++ }
        if ($c -eq ']') { $brackets-- }
    }

    if ($braces -ne 0 -or $parens -ne 0 -or $brackets -ne 0 -or $inString) {
        $problems++
        Write-Output ("{0}: braces={1} parens={2} brackets={3} stringOpen={4}" -f $file.Name, $braces, $parens, $brackets, $inString)
    }
}

if ($problems -eq 0) {
    Write-Output "OK: delimiters balanced in all Swift files"
} else {
    Write-Output ("PROBLEMS: " + $problems)
}
