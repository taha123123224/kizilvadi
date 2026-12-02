# Kızıl Vadi - Poly Haven (CC0) asset indirici
# Kullanım: ASSETLERI_INDIR.bat dosyasına çift tıkla.
# Parametre: -ModelRes 1k|2k  (varsayılan 1k: 4 GB ekran kartı için önerilen)
param(
    [string]$TexRes = "2k",
    [string]$ModelRes = "1k"
)
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = "SilentlyContinue"
$UA = @{ "User-Agent" = "KizilVadi-Godot-Game/1.0 (indie, CC0 asset fetch)" }
$Root = Split-Path -Parent $PSScriptRoot
$TexDir = Join-Path $Root "assets\polyhaven\textures"
$ModelDir = Join-Path $Root "assets\polyhaven\models"
New-Item -ItemType Directory -Force -Path $TexDir, $ModelDir | Out-Null

$Textures = @(
    @{ Slot='grass'; Ids=@('aerial_grass_rock', 'grass_path_2') },
    @{ Slot='forest'; Ids=@('forest_ground_04', 'forrest_ground_01') },
    @{ Slot='dirt'; Ids=@('dry_ground_01', 'brown_mud_dry') },
    @{ Slot='rock'; Ids=@('rock_boulder_cracked', 'aerial_rocks_02') },
    @{ Slot='desert'; Ids=@('red_laterite_soil_stones', 'red_dirt_mud_01') },
    @{ Slot='gravel'; Ids=@('dry_riverbed_rock', 'gravel_road') },
    @{ Slot='road'; Ids=@('gravel_road', 'dirt_floor') },
    @{ Slot='planks'; Ids=@('brown_planks_07', 'old_planks_02') },
    @{ Slot='planks_dark'; Ids=@('dark_planks', 'brown_planks_09') },
    @{ Slot='siding'; Ids=@('raw_plank_wall', 'planks_brown_10') },
    @{ Slot='roof'; Ids=@('roof_planks', 'brown_planks_08') },
    @{ Slot='floor'; Ids=@('old_wood_floor', 'plank_flooring_03') }
)
# Poly Haven'da bulunamazsa ambientCG (CC0) yedeği
$AmbientCG = @{
    'grass' = 'Grass004'
    'forest' = 'Ground037'
    'dirt' = 'Ground054'
    'rock' = 'Rock030'
    'desert' = 'Ground037'
    'gravel' = 'Gravel022'
    'road' = 'Ground048'
    'planks' = 'Planks012'
    'planks_dark' = 'WoodSiding008'
    'siding' = 'WoodSiding008'
    'roof' = 'Planks023'
    'floor' = 'WoodFloor041'
}
$Models = @(
    'pine_tree_01',
    'fir_tree_01',
    'pine_sapling_medium',
    'fir_sapling_medium',
    'pine_sapling_small',
    'dead_tree_trunk',
    'dead_tree_trunk_02',
    'dead_quiver_trunk',
    'quiver_tree_01',
    'quiver_tree_02',
    'boulder_01',
    'namaqualand_boulder_02',
    'namaqualand_boulder_03',
    'namaqualand_boulder_04',
    'namaqualand_boulder_05',
    'namaqualand_boulder_06',
    'namaqualand_cliff_01',
    'namaqualand_cliff_02',
    'rock_face_01',
    'rock_face_02',
    'namaqualand_rocks_01',
    'namaqualand_stones_01',
    'rock_07',
    'rock_09',
    'grass_medium_01',
    'grass_medium_02',
    'grass_bermuda_01',
    'othonna_cerarioides',
    'cheiridopsis_succulent',
    'crystalline_iceplant',
    'dry_branches_medium_01',
    'bark_debris_01',
    'pine_roots',
    'stone_fire_pit',
    'wooden_barrels_01',
    'wooden_crate_02',
    'old_military_crate',
    'wooden_lantern_01',
    'Lantern_01',
    'wooden_axe',
    'rusted_spade_01',
    'wooden_bucket_01',
    'WoodenChair_01',
    'WoodenTable_01',
    'Rockingchair_01',
    'wooden_stool_01',
    'round_wooden_table_01',
    'painted_wooden_bench',
    'wine_bottles_01',
    'old_bed_frame',
    'treasure_chest',
    'medical_box',
    'pot_enamel_01',
    'brass_pot_01',
    'vintage_binocular',
    'seadogs_compass',
    'vintage_lighter',
    'wooden_picnic_table',
    'wooden_bucket_02',
    'wooden_stool_02',
    'painted_wooden_shelves',
    'Shelf_01'
)

function Get-Json($url) {
    return Invoke-RestMethod -Uri $url -Headers $UA -TimeoutSec 60
}
function Save-File($url, $path) {
    if (Test-Path $path) { return $false }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null
    $tmp = "$path.part"
    Invoke-WebRequest -Uri $url -Headers $UA -OutFile $tmp -UseBasicParsing -TimeoutSec 300
    Move-Item -Force $tmp $path
    return $true
}
function Find-Map($files, [string[]]$names) {
    foreach ($n in $names) {
        foreach ($p in $files.PSObject.Properties) {
            if ($p.Name -ieq $n) { return $p.Value }
        }
    }
    return $null
}
function Pick-Url($entry, $res) {
    if ($null -eq $entry) { return $null }
    foreach ($r in @($res, "2k", "1k", "4k")) {
        $e = $entry.$r
        if ($e -and $e.jpg) { return $e.jpg.url }
        if ($e -and $e.png) { return $e.png.url }
    }
    return $null
}

Write-Host ""
Write-Host "=== KIZIL VADI - Poly Haven asset indirici ===" -ForegroundColor Yellow
Write-Host "Kaynak: polyhaven.com (CC0, ticari kullanima acik)" -ForegroundColor DarkGray
Write-Host ""

$ok = 0; $fail = 0
Write-Host "[1/2] Arazi ve yapi dokulari ($TexRes)" -ForegroundColor Cyan
foreach ($t in $Textures) {
    $done = $false
    foreach ($id in $t.Ids) {
        $dir = Join-Path $TexDir $id
        if (Test-Path (Join-Path $dir "albedo.jpg")) { Write-Host "  = $($t.Slot): $id (zaten var)"; $done = $true; break }
        try {
            $f = Get-Json "https://api.polyhaven.com/files/$id"
            $alb = Pick-Url (Find-Map $f @("Diffuse", "diff", "Color")) $TexRes
            $nrm = Pick-Url (Find-Map $f @("nor_gl", "Normal")) $TexRes
            $rgh = Pick-Url (Find-Map $f @("Rough", "rough", "Roughness")) $TexRes
            if (-not $alb) { throw "albedo yok" }
            Write-Host "  + $($t.Slot): $id" -ForegroundColor Green
            Save-File $alb (Join-Path $dir "albedo.jpg") | Out-Null
            if ($nrm) { Save-File $nrm (Join-Path $dir "normal.jpg") | Out-Null }
            if ($rgh) { Save-File $rgh (Join-Path $dir "rough.jpg") | Out-Null }
            $done = $true; $ok++; break
        } catch {
            Write-Host "  ! $id indirilemedi: $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }
    if (-not $done -and $AmbientCG.ContainsKey($t.Slot)) {
        $acg = $AmbientCG[$t.Slot]; $id = $t.Ids[0]; $dir = Join-Path $TexDir $id
        try {
            $res = $TexRes.ToUpper()
            $zip = Join-Path $env:TEMP "$acg.zip"
            Write-Host "  + $($t.Slot): ambientCG $acg (yedek)" -ForegroundColor Green
            Invoke-WebRequest -Uri "https://ambientcg.com/get?file=$($acg)_$($res)-JPG.zip" -Headers $UA -OutFile $zip -UseBasicParsing
            $ex = Join-Path $env:TEMP "acg_$acg"
            Expand-Archive -Force $zip $ex
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
            Copy-Item (Get-ChildItem $ex -Filter "*_Color.jpg" | Select-Object -First 1).FullName (Join-Path $dir "albedo.jpg")
            $n = Get-ChildItem $ex -Filter "*_NormalGL.jpg" | Select-Object -First 1
            if ($n) { Copy-Item $n.FullName (Join-Path $dir "normal.jpg") }
            $r = Get-ChildItem $ex -Filter "*_Roughness.jpg" | Select-Object -First 1
            if ($r) { Copy-Item $r.FullName (Join-Path $dir "rough.jpg") }
            $ok++
        } catch {
            Write-Host "  x $($t.Slot) icin doku bulunamadi, oyun yedek dokuyu kullanacak." -ForegroundColor Red
            $fail++
        }
    }
}

Write-Host ""
Write-Host "[2/2] 3D modeller: agaclar, kayalar, bitkiler, kamp esyalari ($ModelRes)" -ForegroundColor Cyan
$i = 0
foreach ($id in $Models) {
    $i++
    $dir = Join-Path $ModelDir $id
    $main = Join-Path $dir "$id.gltf"
    if (Test-Path $main) { Write-Host "  = [$i/$($Models.Count)] $id (zaten var)"; continue }
    try {
        $f = Get-Json "https://api.polyhaven.com/files/$id"
        $g = $null
        foreach ($r in @($ModelRes, "1k", "2k")) { if ($f.gltf.$r) { $g = $f.gltf.$r.gltf; break } }
        if (-not $g) { throw "gltf yok" }
        Write-Host "  + [$i/$($Models.Count)] $id" -ForegroundColor Green
        foreach ($inc in $g.include.PSObject.Properties) {
            $target = Join-Path $dir ($inc.Name -replace "/", "\")
            Save-File $inc.Value.url $target | Out-Null
        }
        Save-File $g.url $main | Out-Null
        $ok++
    } catch {
        Write-Host "  ! $id indirilemedi: $($_.Exception.Message)" -ForegroundColor DarkYellow
        $fail++
    }
}

Write-Host ""
Write-Host "Bitti: $ok yeni asset, $fail hata." -ForegroundColor Yellow
Write-Host "Simdi Godot'da projeyi ac: ilk acilista dosyalar ice aktarilir (birkac dakika surebilir)." -ForegroundColor Yellow
Write-Host "Lisans: Poly Haven ve ambientCG assetleri CC0 (kamu malı)." -ForegroundColor DarkGray
