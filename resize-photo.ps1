param(
    [Parameter(Mandatory=$true)][string]$Source,
    [Parameter(Mandatory=$true)][string]$Destination,
    [ValidateRange(1,10000)][int]$MaxWidth = 408,
    [ValidateRange(1,10000)][int]$MaxHeight = 120
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$photo = [System.Drawing.Image]::FromFile($Source)
try {
    # Use floating-point overloads: Min(1, ...) can round the ratio to zero.
    $ratio = [Math]::Min(1.0, [Math]::Min([double]$MaxWidth / $photo.Width, [double]$MaxHeight / $photo.Height))
    $width = [Math]::Max(1, [int][Math]::Round($photo.Width * $ratio))
    $height = [Math]::Max(1, [int][Math]::Round($photo.Height * $ratio))
    $thumbnail = New-Object System.Drawing.Bitmap $width,$height
    try {
        $canvas = [System.Drawing.Graphics]::FromImage($thumbnail)
        try {
            $canvas.Clear([System.Drawing.Color]::White)
            $canvas.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $canvas.DrawImage($photo, 0, 0, $width, $height)
        } finally { $canvas.Dispose() }
        $thumbnail.Save($Destination, [System.Drawing.Imaging.ImageFormat]::Bmp)
    } finally { $thumbnail.Dispose() }
} finally { $photo.Dispose() }
