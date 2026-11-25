# Exporta los fotogramas del protagonista 2D desde protagonist_puppet.html con Chrome/Edge headless.
#   powershell -ExecutionPolicy Bypass -File tools\sprite2d\render_protagonist.ps1
# Salida: assets/characters/protagonist_2d/frames/<animacion>/<nn>.png, animations.json y preview_sheet.html
# Después: tools/build_protagonist_sprites.gd crea el recurso SpriteFrames (ver README del directorio).
param([string]$Only = "all")
$ErrorActionPreference = "Stop"
$root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$html = Join-Path $PSScriptRoot "protagonist_puppet.html"
$outDir = Join-Path $root "assets\characters\protagonist_2d\frames"
$browser = @(
  "C:\Program Files\Google\Chrome\Application\chrome.exe",
  "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
  "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
  "C:\Program Files\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw "No se encontró Chrome ni Edge." }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("sombra_puppet_" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $tmp | Out-Null
$dom = Join-Path $tmp "dom.txt"
$url = "file:///" + ($html -replace '\\', '/') + "?export=$Only"
$p = Start-Process -FilePath $browser -PassThru -Wait -RedirectStandardOutput $dom -RedirectStandardError (Join-Path $tmp "err.txt") -ArgumentList @(
  "--headless=new", "--disable-gpu", "--no-sandbox", "--hide-scrollbars", "--user-data-dir=$tmp\profile",
  "--virtual-time-budget=20000", "--dump-dom", $url)
$text = [IO.File]::ReadAllText($dom)
$count = 0; $meta = $null
foreach ($line in $text -split "`n") {
  if ($line -match '^(?:<[^>]+>)*META (\S+)') { $meta = $Matches[1] }
  if ($line -match 'FRAME (\S+) (\d+) ([A-Za-z0-9+/=]+)') {
    $dir = Join-Path $outDir $Matches[1]
    New-Item -ItemType Directory -Force $dir | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $dir ("{0:D2}.png" -f [int]$Matches[2])), [Convert]::FromBase64String($Matches[3]))
    $count++
  }
}
Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
if ($count -eq 0) { throw "El navegador no devolvió fotogramas." }
if ($meta) {
  # nombre:fotogramas:fps:bucle -> animations.json (lo lee build_protagonist_sprites.gd)
  $list = foreach ($m in $meta -split ',') { $f = $m -split ':'; [ordered]@{ name = $f[0]; frames = [int]$f[1]; fps = [double]$f[2]; loop = ($f[3] -eq '1') } }
  ConvertTo-Json @($list) | Out-File -Encoding utf8 (Join-Path (Split-Path $outDir) "animations.json")
}
Write-Host "Fotogramas exportados: $count -> $outDir"
