# Generates a 1024x1024 App Store icon for the iOS app, styled after the Android launcher icon
# (light background, coloured strip on the left, "JW" wordmark).
# ASCII only: PowerShell 5.1 would mis-parse non-ASCII without a BOM.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$res  = Join-Path (Split-Path -Parent $root) 'jwdroid\src-repo\app\src\main\res'
$outDir = Join-Path $root 'JWDroid\Resources\Assets.xcassets\AppIcon.appiconset'

$src = $null
foreach ($d in @('drawable-xxxhdpi','drawable-xxhdpi','drawable-xhdpi','drawable-hdpi','drawable-mdpi','drawable-ldpi')) {
    $p = Join-Path $res "$d\icon.png"
    if (Test-Path $p) { $src = $p; break }
}
if (-not $src) { throw "Android launcher icon not found under $res" }

$img = [System.Drawing.Bitmap]::FromFile($src)
Write-Host ("source: {0} ({1}x{2})" -f $src, $img.Width, $img.Height)

$w = $img.Width; $h = $img.Height

# Average the opaque pixels of each colour group of the source icon:
# green / grey / red strip segments, light background and the dark wordmark.
$groups = @{
    green = @{ r = 0.0; g = 0.0; b = 0.0; n = 0 }
    gray  = @{ r = 0.0; g = 0.0; b = 0.0; n = 0 }
    red   = @{ r = 0.0; g = 0.0; b = 0.0; n = 0 }
    bg    = @{ r = 0.0; g = 0.0; b = 0.0; n = 0 }
    text  = @{ r = 0.0; g = 0.0; b = 0.0; n = 0 }
}
for ($x = 0; $x -lt $w; $x++) {
    for ($y = 0; $y -lt $h; $y++) {
        $px = $img.GetPixel($x, $y)
        if ($px.A -ne 255) { continue }
        $lum = 0.299 * $px.R + 0.587 * $px.G + 0.114 * $px.B
        $key = $null
        if ($px.G -gt $px.R + 15 -and $px.G -gt $px.B + 15) { $key = 'green' }
        elseif ($px.R -gt $px.G + 15 -and $px.R -gt $px.B + 15) { $key = 'red' }
        elseif ($lum -gt 225) { $key = 'bg' }
        elseif ($lum -lt 120 -and [System.Math]::Abs($px.R - $px.G) -lt 20 -and [System.Math]::Abs($px.G - $px.B) -lt 20) { $key = 'text' }
        elseif ($lum -gt 120 -and $lum -lt 200 -and [System.Math]::Abs($px.R - $px.G) -lt 20 -and [System.Math]::Abs($px.G - $px.B) -lt 20) { $key = 'gray' }
        if (-not $key) { continue }
        $g0 = $groups[$key]
        $g0.r += $px.R; $g0.g += $px.G; $g0.b += $px.B; $g0.n++
    }
}

function Avg([string]$key, [int]$fallbackR, [int]$fallbackG, [int]$fallbackB) {
    $g0 = $groups[$key]
    if ($g0.n -eq 0) { return [System.Drawing.Color]::FromArgb(255, $fallbackR, $fallbackG, $fallbackB) }
    return [System.Drawing.Color]::FromArgb(255, [int]($g0.r / $g0.n), [int]($g0.g / $g0.n), [int]($g0.b / $g0.n))
}

$cTop    = Avg 'green' 103 171 103
$cMid    = Avg 'gray'  165 165 165
$cBottom = Avg 'red'   155 87 87
$cBg     = Avg 'bg'    246 246 246
$cText   = Avg 'text'  96 94 94
foreach ($k in $groups.Keys) { Write-Host ("group {0}: {1} px" -f $k, $groups[$k].n) }
Write-Host ("colours: top={0},{1},{2} mid={3},{4},{5} bottom={6},{7},{8} bg={9},{10},{11} text={12},{13},{14}" -f `
    $cTop.R, $cTop.G, $cTop.B, $cMid.R, $cMid.G, $cMid.B, $cBottom.R, $cBottom.G, $cBottom.B, `
    $cBg.R, $cBg.G, $cBg.B, $cText.R, $cText.G, $cText.B)

$size = 1024
$bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$g.Clear($cBg)

# Colour strip on the left, three equal segments.
$stripW = [int]($size * 0.20)
$segH = [int]($size / 3)
$b1 = New-Object System.Drawing.SolidBrush($cTop)
$b2 = New-Object System.Drawing.SolidBrush($cMid)
$b3 = New-Object System.Drawing.SolidBrush($cBottom)
$g.FillRectangle($b1, 0, 0, $stripW, $segH)
$g.FillRectangle($b2, 0, $segH, $stripW, $segH)
$g.FillRectangle($b3, 0, $segH * 2, $stripW, $size - $segH * 2)

# "JW" wordmark, centred in the remaining area.
$font = $null
foreach ($name in @('Segoe UI Black','Arial Black','Verdana')) {
    try { $font = New-Object System.Drawing.Font($name, 300, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel); break } catch { }
}
if (-not $font) { $font = New-Object System.Drawing.Font([System.Drawing.FontFamily]::GenericSansSerif, 300, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel) }
$brush = New-Object System.Drawing.SolidBrush($cText)
$rect = New-Object System.Drawing.RectangleF($stripW, 0, ($size - $stripW), $size)
$fmt = New-Object System.Drawing.StringFormat
$fmt.Alignment = [System.Drawing.StringAlignment]::Center
$fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
$g.DrawString('JW', $font, $brush, $rect, $fmt)

$g.Dispose()
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$out = Join-Path $outDir 'AppIcon.png'
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose(); $img.Dispose()
Write-Host "written: $out"
