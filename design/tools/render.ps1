# Renders every SVG in design/diagrams and design/wireframes to PNG with headless Chrome (2x scale).
param([string]$Root = (Split-Path -Parent $PSScriptRoot))
$chrome = "C:\Program Files\Google\Chrome\Application\chrome.exe"
if (-not (Test-Path $chrome)) { $chrome = "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" }
foreach ($dir in @("diagrams", "wireframes")) {
  $src = Join-Path $Root $dir
  if (-not (Test-Path $src)) { continue }
  $dst = Join-Path $Root "png\$dir"
  New-Item -ItemType Directory -Force $dst | Out-Null
  Get-ChildItem $src -Filter *.svg | ForEach-Object {
    $xml = [xml](Get-Content $_.FullName -Raw)
    $w = [int]$xml.svg.width; $h = [int]$xml.svg.height
    $out = Join-Path $dst ($_.BaseName + ".png")
    $html = Join-Path $env:TEMP ($_.BaseName + "-render.html")
    $uri = ([Uri]$_.FullName).AbsoluteUri
    Set-Content -Encoding utf8 $html "<html><body style='margin:0'><img src='$uri' width='$w' height='$h'></body></html>"
    & $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 --allow-file-access-from-files `
      "--window-size=$w,$h" "--screenshot=$out" ([Uri]$html).AbsoluteUri 2>$null | Out-Null
    Write-Output "rendered $out"
  }
}
