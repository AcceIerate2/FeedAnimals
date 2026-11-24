param([int]$Start=0,[int]$Count=10)
Add-Type -AssemblyName System.Drawing
$names=(Get-Content "$PSScriptRoot/metadata/request.json" | ConvertFrom-Json).animals | Select-Object -Skip $Start -First $Count
$canvas=New-Object System.Drawing.Bitmap(1500,([int][Math]::Ceiling($names.Count/5)*440))
$g=[System.Drawing.Graphics]::FromImage($canvas)
$g.Clear([System.Drawing.Color]::FromArgb(90,90,105))
$font=New-Object System.Drawing.Font('Arial',13)
$i=0
foreach($name in $names) {
 $x=($i%5)*300;$y=[int][Math]::Floor($i/5)*440
 $g.DrawString($name,$font,[System.Drawing.Brushes]::White,$x+6,$y+2)
 $ref="$PSScriptRoot/refs/$name-primary.png"
 if(Test-Path $ref){$im=[System.Drawing.Image]::FromFile($ref);$g.DrawImage($im,(New-Object System.Drawing.Rectangle($x,($y+25),300,160)),(New-Object System.Drawing.Rectangle(150,100,1200,640)),[System.Drawing.GraphicsUnit]::Pixel);$im.Dispose()}
 $out="$PSScriptRoot/individual/$name.png"
 if(Test-Path $out){$im=[System.Drawing.Image]::FromFile($out);$g.DrawImage($im,$x+25,$y+185,250,250);$im.Dispose()}
 $i++
}
$path="$PSScriptRoot/review-$Start.png"
$canvas.Save($path,[System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose();$font.Dispose();$canvas.Dispose()
Write-Output $path


