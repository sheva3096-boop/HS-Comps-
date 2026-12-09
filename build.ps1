# Збирає дані збірок і вбудовує їх у index.html
# Запуск: powershell -ExecutionPolicy Bypass -File build.ps1   (результат: site\index.html)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
Add-Type -AssemblyName System.Web.Extensions
Add-Type -AssemblyName System.Net.Http
$ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$ser.MaxJsonLength = [int]::MaxValue
$ser.RecursionLimit = 1000

$handler = New-Object System.Net.Http.HttpClientHandler
$handler.AutomaticDecompression = [System.Net.DecompressionMethods]::GZip -bor [System.Net.DecompressionMethods]::Deflate
$http = New-Object System.Net.Http.HttpClient($handler)
$http.DefaultRequestHeaders.UserAgent.ParseAdd('bg-comps-builder/1.0')

function Get-Json($url) {
  Write-Host "  $url"
  $bytes = $http.GetByteArrayAsync($url).Result
  if ($bytes.Length -gt 2 -and $bytes[0] -eq 0x1f -and $bytes[1] -eq 0x8b) {
    $ms = New-Object System.IO.MemoryStream(,$bytes)
    $gz = New-Object System.IO.Compression.GZipStream($ms, [System.IO.Compression.CompressionMode]::Decompress)
    $out = New-Object System.IO.MemoryStream
    $gz.CopyTo($out); $bytes = $out.ToArray()
  }
  return $ser.DeserializeObject([System.Text.Encoding]::UTF8.GetString($bytes))
}
function Read-Snap($name) {
  $p = Join-Path $root "snapshots\$name"
  return $ser.DeserializeObject([System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8))
}

Write-Host 'Firestone...'
$strat = Get-Json 'https://static.zerotoheroes.com/hearthstone/data/battlegrounds-strategies/bgs-comps-strategies.gz.json'
$stats = Get-Json 'https://static.zerotoheroes.com/api/bgs/comp-stats/last-patch/overview-v3.gz.json'
Write-Host 'HearthstoneJSON...'
$cards = Get-Json 'https://api.hearthstonejson.com/v1/latest/enUS/cards.json'
$cardsRu = Get-Json 'https://api.hearthstonejson.com/v1/latest/ruRU/cards.json'
$ruName = @{}
foreach ($c in $cardsRu) { $ruName[$c['id']] = $c['name'] }
$cardsRu = $null

$fsComps = @()
$needIds = @{}
$stratList = if ($strat -is [System.Collections.IDictionary]) { $strat.Values } else { $strat }
foreach ($c in $stratList) {
  if (-not $c['name']) { continue }
  $cl = @()
  foreach ($k in $c['cards']) { $cl += ,@($k['cardId'], $k['status']); $needIds[$k['cardId']] = 1 }
  $tips = @()
  foreach ($t in $c['tips']) { $tips += @{ tip = $t['tip']; when = $t['whenToCommit']; author = $t['author']; date = $t['date'] } }
  $fsComps += @{ id = $c['compId']; name = $c['name']; tier = $c['powerLevel']; diff = $c['difficulty']; patch = $c['patchNumber']; cards = $cl; tips = $tips }
}

function Get-Mmr($s, $mmr) {
  $a = $s['averagePlacementAtMmr'] | Where-Object { $_['mmr'] -eq $mmr } | Select-Object -First 1
  $d = $s['placementDistributionAtMmr'] | Where-Object { $_['mmr'] -eq $mmr } | Select-Object -First 1
  $top4 = $null
  if ($d) {
    $tot = 0; $t4 = 0
    foreach ($r in $d['placementDistribution']) { $tot += $r['totalMatches']; if ($r['rank'] -le 4) { $t4 += $r['totalMatches'] } }
    if ($tot -gt 0) { $top4 = [math]::Round(100.0 * $t4 / $tot, 1) }
  }
  if (-not $a) { return $null }
  return @{ n = $a['dataPoints']; avg = [math]::Round($a['placement'], 3); top4 = $top4 }
}
$fsStats = @()
foreach ($s in $stats['compStats']) {
  $fsStats += @{ id = $s['archetype']; all = (Get-Mmr $s 100); high = (Get-Mmr $s 25) }
}

$hsr = Read-Snap 'hsreplay.json'
$needDbf = @{}
foreach ($c in $hsr['comps']) { foreach ($d in $c['core']) { $needDbf[[string]$d] = 1 } }

$race = @{ ABERRATION='ab'; BEAST='be'; DEMON='de'; DRAGON='dr'; ELEMENTAL='el'; MECHANICAL='me'; MURLOC='mu'; PIRATE='pi'; QUILBOAR='qu'; UNDEAD='un'; NAGA='na'; ALL='all' }
$cardOut = @{}
foreach ($c in $cards) {
  $id = $c['id']
  $pool = $c['isBattlegroundsPoolMinion'] -or $c['isBattlegroundsPoolSpell']
  if (-not ($pool -or $needIds.ContainsKey($id) -or $needDbf.ContainsKey([string]$c['dbfId']))) { continue }
  $rs = @()
  $rl = $c['races']; if (-not $rl -and $c['race']) { $rl = @($c['race']) }
  foreach ($r in $rl) { if ($race.ContainsKey($r)) { $rs += $race[$r] } }
  $kind = 'm'; if ($c['type'] -eq 'BATTLEGROUND_SPELL' -or $c['type'] -eq 'SPELL') { $kind = 's' }
  $tl = $c['techLevel']; if (-not $tl) { $tl = $c['battlegroundsSpellTier'] }; if (-not $tl) { $tl = 0 }
  $ru = $ruName[$id]; if (-not $ru) { $ru = $c['name'] }
  $cardOut[$id] = @($c['name'], ($rs -join ','), $tl, $c['dbfId'], $kind, [bool]$pool, $ru)
}

$data = @{
  built = (Get-Date).ToUniversalTime().ToString('o')
  fs = @{ updated = $stats['lastUpdateDate']; comps = $fsComps; stats = $fsStats }
  hsr = $hsr
  monk = (Read-Snap 'hsmonk.json')
  bb = (Read-Snap 'battlebytes.json')
  cards = $cardOut
}
$json = $ser.Serialize($data).Replace('</', '<\/')
$tpl = [System.IO.File]::ReadAllText((Join-Path $root 'app.html'), [System.Text.Encoding]::UTF8)
$html = $tpl.Replace('/*__DATA__*/null', $json)
$utf8 = New-Object System.Text.UTF8Encoding($false)
$site = Join-Path $root 'site'
New-Item -ItemType Directory -Force $site | Out-Null
[System.IO.File]::WriteAllText((Join-Path $site 'index.html'), $html, $utf8)
foreach ($f in @('icon.png', 'manifest.webmanifest')) {
  $src = Join-Path $root "public\$f"
  if (Test-Path $src) { Copy-Item $src (Join-Path $site $f) -Force }
}
Write-Host ("Готово: site\index.html ({0:N0} КБ, карт: {1}, збірок FS: {2})" -f ($html.Length/1024), $cardOut.Count, $fsComps.Count)
