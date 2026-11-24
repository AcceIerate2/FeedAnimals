$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$request=Get-Content "$PSScriptRoot/metadata/request.json" | ConvertFrom-Json
$rows=@()
foreach($name in $request.animals) {
 $path=Join-Path $PSScriptRoot "individual/$name.png"
 if(!(Test-Path -LiteralPath $path)){throw "Missing $name"}
 $im=[System.Drawing.Bitmap]::FromFile($path)
 try {
  if($im.Width -ne 1024 -or $im.Height -ne 1024){throw "Wrong dimensions: $name"}
  $borderMax=0
  for($p=0;$p -lt 1024;$p++){foreach($a in @($im.GetPixel($p,0).A,$im.GetPixel($p,1023).A,$im.GetPixel(0,$p).A,$im.GetPixel(1023,$p).A)){$borderMax=[Math]::Max($borderMax,$a)}}
  if($borderMax -gt 0){throw "Nontransparent border: $name"}
  $rows += [pscustomobject]@{name=$name;file="individual/$name.png";width=$im.Width;height=$im.Height;transparentBorder=$true;sha256=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash}
 } finally {$im.Dispose()}
}
$manifest=[pscustomobject]@{count=$rows.Count;method='Built-in image generation from three Studio references per animal';style='Approved Crab-left-outline-v2';fidelity='Reference-guided recreation; not a deterministic mesh render or exact stud-count guarantee';excluded=$request.skip;icons=$rows}
$manifest | ConvertTo-Json -Depth 5 | Set-Content "$PSScriptRoot/manifest.json"
$cards=foreach($row in $rows){'<figure><img loading="lazy" src="'+$row.file+'"><figcaption>'+$row.name+'</figcaption></figure>'}
$html='<!doctype html><html><head><meta charset="utf-8"><title>70 animal icons</title><style>body{margin:30px;background:#262936;color:white;font:16px Arial}main{display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:16px}figure{margin:0;border-radius:16px;background:#575568;padding:12px;text-align:center}img{width:100%;aspect-ratio:1;object-fit:contain}h1{font-size:24px}</style></head><body><h1>70 normal animal icons</h1><p>1024 × 1024 transparent PNGs · approved crab lighting and black outline</p><main>'+($cards -join '')+'</main></body></html>'
$html | Set-Content "$PSScriptRoot/gallery.html" -Encoding UTF8
Compress-Archive -Path "$PSScriptRoot/individual","$PSScriptRoot/manifest.json","$PSScriptRoot/gallery.html" -DestinationPath "$PSScriptRoot/AnimalIcons-Normal-70.zip" -Force
Write-Output "Verified and packaged $($rows.Count) transparent 1024x1024 PNGs."
