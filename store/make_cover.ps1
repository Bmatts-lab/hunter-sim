# Makes the itch.io cover (630x500) from a 1600x900 game screenshot: crops, adds a dark gradient and the logo text.
# Usage: powershell -File make_cover.ps1 -Src shot.png -X 200 -Y 0 -W 1134 -H 900 [-Out cover.png] [-Version 0.6.1]
param([string]$Src, [int]$X = 233, [int]$Y = 0, [int]$W = 1134, [int]$H = 900, [string]$Out = "$PSScriptRoot\cover.png", [string]$Version = "")
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Src)
$cw = 630; $ch = 500
$bmp = New-Object System.Drawing.Bitmap $cw, $ch
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
$g.DrawImage($img,(New-Object System.Drawing.Rectangle 0, 0, $cw, $ch), (New-Object System.Drawing.Rectangle $X, $Y, $W, $H), 'Pixel')
# darken the top for the title and the bottom for the tagline
$top = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Point 0, 0), (New-Object System.Drawing.Point 0, 170), [System.Drawing.Color]::FromArgb(170, 8, 12, 10), [System.Drawing.Color]::FromArgb(0, 8, 12, 10))
$g.FillRectangle($top, 0, 0, $cw, 170)
$bot = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Point 0, 390), (New-Object System.Drawing.Point 0, 500), [System.Drawing.Color]::FromArgb(0, 8, 12, 10), [System.Drawing.Color]::FromArgb(190, 8, 12, 10))
$g.FillRectangle($bot, 0, 390, $cw, 110)
$f1 = New-Object System.Drawing.Font "Segoe UI Semibold", 54
$white = [System.Drawing.Brushes]::White
$amber = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 232, 163, 58))
$shadow = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150, 0, 0, 0))
$fmt = [System.Drawing.StringFormat]::GenericTypographic
$w1 = $g.MeasureString("HUNTER", $f1, 2000, $fmt).Width + 22; $w2 = $g.MeasureString("SIM", $f1, 2000, $fmt).Width
$x0 = ($cw - $w1 - $w2) / 2; $y0 = 26
$g.DrawString("HUNTER ", $f1, $shadow, $x0 + 2, $y0 + 3, $fmt); $g.DrawString("SIM", $f1, $shadow, $x0 + $w1 + 2, $y0 + 3, $fmt)
$g.DrawString("HUNTER ", $f1, $white, $x0, $y0, $fmt); $g.DrawString("SIM", $f1, $amber, $x0 + $w1, $y0, $fmt)
$f2 = New-Object System.Drawing.Font "Segoe UI", 15
$tag = "Read the wind. Follow the tracks. Make the shot."
$tw = $g.MeasureString($tag, $f2, 2000, $fmt).Width
$g.DrawString($tag, $f2, $white, ($cw - $tw) / 2, 455, $fmt)
if ($Version -ne "") { $f3 = New-Object System.Drawing.Font "Segoe UI", 9; $g.DrawString("v$Version early access", $f3, (New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(200, 255, 255, 255))), 8, 482, $fmt) }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$img.Dispose(); $bmp.Dispose()
"cover written: $Out"
