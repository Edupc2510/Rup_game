# Exporta los dos hermanos peluche (Puerta de la Estrella) desde protagonist_puppet.html:
#   powershell -ExecutionPolicy Bypass -File tools\sprite2d\render_plush_siblings.ps1
# Salida: assets/characters/plush/<variante>.png (fotograma 0 de idle_down, 512x512, pies en y = 492)
$ErrorActionPreference = "Stop"
$root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$html = Join-Path $PSScriptRoot "protagonist_puppet.html"
$outDir = Join-Path $root "assets\characters\plush"
New-Item -ItemType Directory -Force $outDir | Out-Null
$browser = @(
  "C:\Program Files\Google\Chrome\Application\chrome.exe",
  "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
  "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
  "C:\Program Files\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw "No se encontró Chrome ni Edge." }
foreach ($variant in @("hilo", "retal")) {
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ("sombra_plush_" + [Guid]::NewGuid().ToString("N"))
  New-Item -ItemType Directory -Force $tmp | Out-Null
  $dom = Join-Path $tmp "dom.txt"
  $url = "file:///" + $html.ToString().Replace([char]92, [char]47) + "?export=idle_down&variant=$variant"
  Start-Process -FilePath $browser -Wait -RedirectStandardOutput $dom -RedirectStandardError (Join-Path $tmp "err.txt") -ArgumentList @(
    "--headless=new", "--disable-gpu", "--no-sandbox", "--hide-scrollbars", "--user-data-dir=$tmp\profile",
    "--virtual-time-budget=20000", "--dump-dom", $url) | Out-Null
  $text = [IO.File]::ReadAllText($dom)
  $done = $false
  foreach ($line in $text -split "`n") {
    if ($line -match 'FRAME idle_down 0 ([A-Za-z0-9+/=]+)') {
      [IO.File]::WriteAllBytes((Join-Path $outDir "$variant.png"), [Convert]::FromBase64String($Matches[1]))
      $done = $true; break
    }
  }
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
  if (-not $done) { throw "Sin fotograma para $variant" }
  Write-Output "plush $variant"
}
