param([switch]$Compatibility)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$dist = Join-Path $root 'dist'
if (Test-Path $dist) { Remove-Item $dist -Recurse -Force }
New-Item -ItemType Directory -Force $dist | Out-Null
Copy-Item 'build/Release/WebPStudio.exe' "$dist/WebPStudio.exe"

# Ship app-local redistributable DLLs instead of duplicating a complete VC installer.
$vswhere = Join-Path "${env:ProgramFiles(x86)}" 'Microsoft Visual Studio/Installer/vswhere.exe'
$crt = $null
if (Test-Path $vswhere) {
    $vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if ($vs -and (Test-Path "$vs/VC/Redist/MSVC")) {
        $crt = Get-ChildItem "$vs/VC/Redist/MSVC" -Directory | Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName 'x64/Microsoft.VC143.CRT' } |
            Where-Object { Test-Path $_ } | Select-Object -First 1
    }
}
$deployArgs = @('--release', '--qmldir', 'qml', '--dir', $dist, '--no-translations', '--no-virtualkeyboard')
if ($crt) { $deployArgs += '--no-compiler-runtime' }
if (-not $Compatibility) { $deployArgs += '--no-opengl-sw' }
$deployArgs += "$dist/WebPStudio.exe"
& windeployqt @deployArgs
if ($LASTEXITCODE -ne 0) { throw 'Qt deployment failed' }
if ($crt) { Copy-Item "$crt/*.dll" $dist -Force }
else { Write-Warning 'App-local VC CRT not found; retained standard Qt compiler runtime deployment.' }

# The app explicitly selects Qt Quick Controls Basic. Keep Basic and shared
# implementation modules; omit alternative visual styles and developer tooling.
$controls = Join-Path $dist 'qml/QtQuick/Controls'
foreach ($style in @('Fusion','Imagine','Material','Universal','Windows','FluentWinUI3','macOS','iOS')) {
    $path = Join-Path $controls $style
    if (Test-Path $path) { Remove-Item $path -Recurse -Force }
    # The corresponding style-specific libraries are not used by Basic.
    Get-ChildItem $dist -Filter "Qt6QuickControls2$style*.dll" | Remove-Item -Force
}
if (Test-Path "$dist/qmltooling") { Remove-Item "$dist/qmltooling" -Recurse -Force }

# Preserve every advertised input codec and SVG icons. BMP and PNG are built
# into QtGui; GIF, JPEG and TIFF require plugins. ICO is retained for Windows.
$required = @('qgif.dll','qjpeg.dll','qtiff.dll','qsvg.dll','qico.dll')
if (Test-Path "$dist/imageformats") {
    Get-ChildItem "$dist/imageformats" -Filter '*.dll' |
        Where-Object { $_.Name -notin $required } | Remove-Item -Force
}
# QML runtime does not use tooling-only type descriptions.
Get-ChildItem "$dist/qml" -Recurse -Filter '*.qmltypes' -ErrorAction SilentlyContinue | Remove-Item -Force
Copy-Item 'README.md' "$dist/README.md"
New-Item -ItemType Directory -Force "$dist/licenses" | Out-Null
Copy-Item 'assets/lucide/NOTICE.md' "$dist/licenses/Lucide-NOTICE.md"
$qtBin = Split-Path -Parent (Get-Command windeployqt).Source
$qtRoot = Split-Path -Parent $qtBin
if (Test-Path "$qtRoot/LICENSES") { Copy-Item "$qtRoot/LICENSES" "$dist/licenses/Qt" -Recurse -Force }
$webpRoot = Join-Path $root 'third_party/libwebp-1.6.0-windows-x64'
foreach ($notice in @('COPYING','LICENSE','PATENTS')) {
    if (Test-Path "$webpRoot/$notice") { Copy-Item "$webpRoot/$notice" "$dist/licenses/libwebp-$notice" }
}
$files = Get-ChildItem $dist -Recurse -File
$bytes = ($files | Measure-Object Length -Sum).Sum
Write-Host ("Deployed {0} files; {1:N1} MiB uncompressed." -f $files.Count, ($bytes / 1MB))
$files | Sort-Object Length -Descending | Select-Object -First 12 Name,Length | Format-Table
