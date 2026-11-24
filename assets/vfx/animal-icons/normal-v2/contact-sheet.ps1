$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$names=(Get-Content "$PSScriptRoot/metadata/request.json" | ConvertFrom-Json).animals
$canvas=New-Object System.Drawing.Bitmap(1600,1400)
$g=[System.Drawing.Graphics]::FromImage($canvas)
$g.Clear([System.Drawing.Color]::FromArgb(60,62,78))
$font=New-Object System.Drawing.Font('Arial',10)
$i=0
foreach($name in $names){
 $x=($i%10)*160;$y=[int][Math]::Floor($i/10)*200
 $im=[System.Drawing.Image]::FromFile("$PSScriptRoot/individual/$name.png")
 $g.DrawImage($im,$x,$y,160,160);$im.Dispose()
 $g.DrawString($name,$font,[System.Drawing.Brushes]::White,$x+4,$y+165)
 $i++
}
$canvas.Save("$PSScriptRoot/All-70-preview.png",[System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose();$font.Dispose();$canvas.Dispose()
