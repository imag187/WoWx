# Regenerates the keyboard keycap textures (32-bit TGA, WoW-compatible). Tweak colors here and re-run.
Add-Type -AssemblyName System.Drawing

$outDir = $PSScriptRoot
$scale = 4

function New-RoundedPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Save-Tga([System.Drawing.Bitmap]$bmp, [string]$file) {
    $w = $bmp.Width; $h = $bmp.Height
    $bytes = New-Object byte[] (18 + $w * $h * 4)
    $bytes[2] = 2
    $bytes[12] = $w -band 255; $bytes[13] = ($w -shr 8) -band 255
    $bytes[14] = $h -band 255; $bytes[15] = ($h -shr 8) -band 255
    $bytes[16] = 32
    $bytes[17] = 0x28
    $i = 18
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $bmp.GetPixel($x, $y)
            $bytes[$i] = $c.B; $bytes[$i + 1] = $c.G; $bytes[$i + 2] = $c.R; $bytes[$i + 3] = $c.A
            $i += 4
        }
    }
    [System.IO.File]::WriteAllBytes($file, $bytes)
}

function New-KeyCap([int]$w, [int]$h, [string]$name) {
    $bw = $w * $scale; $bh = $h * $scale
    $big = New-Object System.Drawing.Bitmap($bw, $bh, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($big)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)

    $m = 2 * $scale
    $radius = [Math]::Min($bw, $bh) * 0.26
    $outer = New-RoundedPath $m $m ($bw - 2 * $m) ($bh - 2 * $m) $radius

    $rect = New-Object System.Drawing.RectangleF(0, 0, $bw, $bh)
    $fill = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, [System.Drawing.Color]::FromArgb(255, 84, 88, 97), [System.Drawing.Color]::FromArgb(255, 42, 45, 52), 90)
    $g.FillPath($fill, $outer)

    $g.SetClip($outer)
    $lip = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(70, 0, 0, 0))
    $g.FillRectangle($lip, 0, $bh * 0.84, $bw, $bh)
    $g.ResetClip()

    $inset = 4 * $scale
    $inner = New-RoundedPath $inset $inset ($bw - 2 * $inset) ($bh - 2 * $inset - ($bh * 0.08)) ($radius * 0.72)
    $hi = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(46, 255, 255, 255)), ([single](1.5 * $scale))
    $g.DrawPath($hi, $inner)

    $border = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(255, 158, 164, 175)), ([single](2.2 * $scale))
    $g.DrawPath($border, $outer)
    $g.Dispose()

    $small = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g2 = [System.Drawing.Graphics]::FromImage($small)
    $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g2.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g2.Clear([System.Drawing.Color]::Transparent)
    $g2.DrawImage($big, 0, 0, $w, $h)
    $g2.Dispose()

    Save-Tga $small (Join-Path $outDir "$name.tga")
    $small.Save((Join-Path $env:TEMP "$name-preview.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $small.Dispose(); $big.Dispose()
}

New-KeyCap 64 64 "KeyCap"
New-KeyCap 128 64 "KeyCapWide"
