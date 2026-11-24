param([string]$ManifestPath = "$PSScriptRoot/generation-manifest.json")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if (-not ('ShopIconBounds' -as [type])) {
    Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
public static class ShopIconBounds {
    public static Rectangle Find(Bitmap image) {
        int left=image.Width, top=image.Height, right=-1, bottom=-1;
        for(int y=0;y<image.Height;y++) for(int x=0;x<image.Width;x++) {
            if(image.GetPixel(x,y).A > 1) {
                left=Math.Min(left,x); top=Math.Min(top,y);
                right=Math.Max(right,x); bottom=Math.Max(bottom,y);
            }
        }
        if(right<left) throw new Exception("Empty transparent icon");
        left=Math.Max(0,left-2); top=Math.Max(0,top-2);
        right=Math.Min(image.Width-1,right+2); bottom=Math.Min(image.Height-1,bottom+2);
        return new Rectangle(left,top,right-left+1,bottom-top+1);
    }
}
'@
}
$entries = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
foreach ($entry in $entries) {
    $destination = Join-Path $PSScriptRoot ($entry.group + '/' + $entry.name + '.png')
    New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
    $source = [System.Drawing.Bitmap]::FromFile($entry.source)
    $output = New-Object System.Drawing.Bitmap(1024,1024,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($output)
    try {
        $graphics.Clear([System.Drawing.Color]::Transparent)
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $bounds = [ShopIconBounds]::Find($source)
        $scale = 870.0 / [Math]::Max($bounds.Width, $bounds.Height)
        $width = [int][Math]::Round($bounds.Width * $scale)
        $height = [int][Math]::Round($bounds.Height * $scale)
        $destinationRect = New-Object System.Drawing.Rectangle([int]((1024-$width)/2), [int]((1024-$height)/2), $width, $height)
        $graphics.DrawImage($source, $destinationRect, $bounds, [System.Drawing.GraphicsUnit]::Pixel)
        $output.Save($destination, [System.Drawing.Imaging.ImageFormat]::Png)
        [pscustomobject]@{ Name=$entry.name; Width=$output.Width; Height=$output.Height; CornerAlpha=$output.GetPixel(0,0).A; SourceCornerAlpha=$source.GetPixel(0,0).A }
    } finally {
        $graphics.Dispose()
        $output.Dispose()
        $source.Dispose()
    }
}
