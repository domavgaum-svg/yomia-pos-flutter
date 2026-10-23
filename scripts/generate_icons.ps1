Add-Type -AssemblyName System.Drawing

function Resize-Image($srcPath, $destPath, $w, $h) {
    $src = [System.Drawing.Image]::FromFile($srcPath)
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.DrawImage($src, 0, 0, $w, $h)
    $g.Dispose()
    $src.Dispose()
    $bmp.Save($destPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

$resBase = 'android/app/src/main/res'
$densities = @(
    @{ name='mdpi';    legacy=48;  adaptive=108 },
    @{ name='hdpi';    legacy=72;  adaptive=162 },
    @{ name='xhdpi';   legacy=96;  adaptive=216 },
    @{ name='xxhdpi';  legacy=144; adaptive=324 },
    @{ name='xxxhdpi'; legacy=192; adaptive=432 }
)

foreach ($d in $densities) {
    $dir = Join-Path $resBase ('mipmap-' + $d.name)
    if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    
    # Legacy icon
    Resize-Image 'assets/brand/icon_1024.png' (Join-Path $dir 'ic_launcher.png') $d.legacy $d.legacy
    # Adaptive foreground
    Resize-Image 'assets/brand/icon_foreground_1024.png' (Join-Path $dir 'ic_launcher_foreground.png') $d.adaptive $d.adaptive
    # Adaptive monochrome
    Resize-Image 'assets/brand/icon_monochrome_1024.png' (Join-Path $dir 'ic_launcher_monochrome.png') $d.adaptive $d.adaptive
}
Write-Host 'Android mipmap icons generated successfully!'
