$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = $PSScriptRoot
$manifest = Get-Content -LiteralPath (Join-Path $root 'sources.json') -Raw | ConvertFrom-Json
$outDir = Join-Path $root 'individual'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
foreach ($entry in $manifest) {
    $sheetPath = Join-Path $root ($entry.zone + '-v3.png')
    if ($entry.source -ne $sheetPath) { Copy-Item -LiteralPath $entry.source -Destination $sheetPath -Force }
    $sheet = [System.Drawing.Bitmap]::FromFile($sheetPath)
    try {
        for ($i = 0; $i -lt 8; $i++) {
            $col = $i % 4
            $row = [math]::Floor($i / 4)
            $x0 = [int][math]::Round($col * $sheet.Width / 4)
            $x1 = [int][math]::Round(($col + 1) * $sheet.Width / 4)
            $y0 = [int][math]::Round($row * $sheet.Height / 2)
            $y1 = [int][math]::Round(($row + 1) * $sheet.Height / 2)
            $rect = New-Object System.Drawing.Rectangle($x0,$y0,($x1-$x0),($y1-$y0))
            $icon = $sheet.Clone($rect, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            try { $icon.Save((Join-Path $outDir ($entry.names[$i] + '.png')), [System.Drawing.Imaging.ImageFormat]::Png) } finally { $icon.Dispose() }
        }
    } finally { $sheet.Dispose() }
}
Write-Output ('Exported ' + (Get-ChildItem -LiteralPath $outDir -Filter '*.png').Count + ' icons')
