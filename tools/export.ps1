param([string]$Godot = $env:GODOT)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
if (-not $Godot) {
    $installed = Get-Command godot -ErrorAction SilentlyContinue
    if ($installed) { $Godot = $installed.Source }
    else { $Godot = "$HOME\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
}
if ((& $Godot --version) -notlike "4.7.2.*") { throw 'Perlu Godot 4.7.2 beserta template ekspor.' }
New-Item -ItemType Directory -Force -Path dist,dist/web,dist/windows | Out-Null
New-Item -ItemType File -Force -Path dist/.gdignore,dist/web/.nojekyll | Out-Null
function Invoke-AstraBuild([string]$Name,[string[]]$Flags) {
    $log = "$PWD\dist\$Name.log"
    & $Godot --headless --path . --log-file $log @Flags | Out-Null
    if ($LASTEXITCODE -or (Select-String -LiteralPath $log -Pattern "SCRIPT ERROR|Export failed|Failed to load script")) {
        throw "Godot gagal. Periksa $log"
    }
}
Invoke-AstraBuild 'import' @('--import')
Invoke-AstraBuild 'web' @('--export-release','Web','dist/web/index.html')
Invoke-AstraBuild 'windows' @('--export-release','Windows Desktop','dist/windows/Astra-Star-Quest.exe')
Copy-Item -LiteralPath web/manifest.webmanifest -Destination dist/web
Add-Type -AssemblyName System.Drawing
foreach ($size in 192,512) {
    $icon = [System.Drawing.Bitmap]::new($size,$size)
    $brush = [System.Drawing.Graphics]::FromImage($icon)
    $brush.Clear([System.Drawing.Color]::FromArgb(16,18,41))
    $pixel = $size / 16
    $star = 1,1,3,3,7,13,11,7,7,9,5,3
    for ($j=0; $j -lt $star.Length; $j++) {
        $tint = if ($j -lt 7) { [System.Drawing.Brushes]::Gold } else { [System.Drawing.Brushes]::Orange }
        $brush.FillRectangle($tint,(16-$star[$j])*$pixel/2,($j+2)*$pixel,$star[$j]*$pixel,$pixel)
    }
    $brush.FillRectangle([System.Drawing.Brushes]::LightCyan,11*$pixel,3*$pixel,$pixel,$pixel)
    $icon.Save("$PWD\dist\web\icon-$size.png",[System.Drawing.Imaging.ImageFormat]::Png)
    $brush.Dispose()
    $icon.Dispose()
}
$release = ((Get-FileHash -LiteralPath dist/web/index.pck,dist/web/index.html,dist/web/manifest.webmanifest,dist/web/index.wasm,dist/web/index.js,dist/web/icon-192.png,dist/web/icon-512.png).Hash -join '')
(Get-Content -Raw -LiteralPath web/sw.js).Replace('BUILD_ID',$release) | Set-Content -Encoding UTF8 -LiteralPath dist/web/sw.js
Add-Type -AssemblyName System.IO.Compression.FileSystem
foreach ($kind in 'web','windows') {
    Copy-Item -LiteralPath tools/GODOT.txt -Destination "dist/$kind"
    $name = if ($kind -eq 'web') { 'Astra-Web' } else { 'Astra-Windows-x64' }
    $temp = "$PWD\dist\$name-$([guid]::NewGuid()).zip"
    [IO.Compression.ZipFile]::CreateFromDirectory("$PWD\dist\$kind",$temp)
    Move-Item -LiteralPath $temp -Destination "$PWD\dist\$name.zip" -Force
    Write-Output "dist/$name.zip"
}
