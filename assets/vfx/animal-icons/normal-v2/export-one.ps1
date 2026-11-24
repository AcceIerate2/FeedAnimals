param([Parameter(Mandatory=$true)][string]$Source,[Parameter(Mandatory=$true)][string]$Name)
$ErrorActionPreference='Stop'
if ($Name -notmatch '^[A-Za-z0-9]+$') { throw 'Invalid animal name' }
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
public static class AnimalIconBounds {
 public static Rectangle Find(Bitmap b) {
  int l=b.Width,t=b.Height,r=-1,d=-1;
  for(int y=0;y<b.Height;y++) for(int x=0;x<b.Width;x++) if(b.GetPixel(x,y).A>2) {l=Math.Min(l,x);t=Math.Min(t,y);r=Math.Max(r,x);d=Math.Max(d,y);}
  if(r<0) throw new Exception("Empty icon");
  l=Math.Max(0,l-2);t=Math.Max(0,t-2);r=Math.Min(b.Width-1,r+2);d=Math.Min(b.Height-1,d+2);
  return new Rectangle(l,t,r-l+1,d-t+1);
 }
}
'@
$inputImage=[System.Drawing.Bitmap]::FromFile($Source)
$outputImage=New-Object System.Drawing.Bitmap(1024,1024,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$graphics=[System.Drawing.Graphics]::FromImage($outputImage)
try {
 $graphics.Clear([System.Drawing.Color]::Transparent)
 $graphics.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
 $bounds=[AnimalIconBounds]::Find($inputImage)
 $scale=870.0/[Math]::Max($bounds.Width,$bounds.Height)
 $width=[int][Math]::Round($bounds.Width*$scale); $height=[int][Math]::Round($bounds.Height*$scale)
 $dest=New-Object System.Drawing.Rectangle([int]((1024-$width)/2),[int]((1024-$height)/2),$width,$height)
 $graphics.DrawImage($inputImage,$dest,$bounds,[System.Drawing.GraphicsUnit]::Pixel)
 $outputPath=Join-Path $PSScriptRoot "individual/$Name.png"
 $outputImage.Save($outputPath,[System.Drawing.Imaging.ImageFormat]::Png)
 [pscustomobject]@{Name=$Name;Width=1024;Height=1024;CornerAlpha=$outputImage.GetPixel(0,0).A;SourceCornerAlpha=$inputImage.GetPixel(0,0).A;Path=$outputPath}|ConvertTo-Json -Compress
} finally { $graphics.Dispose();$outputImage.Dispose();$inputImage.Dispose() }
