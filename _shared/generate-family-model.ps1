param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [Parameter(Mandatory)][string]$ModelDataPath
)
$ErrorActionPreference = 'Stop'

$materials = @{
    wood = @{ Color='0.58 0.42 0.27 1'; Specular='0.08 0.07 0.06 1'; Transparency=$false }
    metal = @{ Color='0.28 0.29 0.29 1'; Specular='0.32 0.32 0.32 1'; Transparency=$false }
    fabric = @{ Color='0.55 0.52 0.46 1'; Specular='0.05 0.05 0.05 1'; Transparency=$false }
    white = @{ Color='0.88 0.88 0.84 1'; Specular='0.12 0.12 0.12 1'; Transparency=$false }
    glass = @{ Color='0.72 0.82 0.84 0.35'; Specular='0.45 0.48 0.48 1'; Transparency=$true }
}

if (-not (Test-Path -LiteralPath $ModelDataPath -PathType Leaf)) {
    throw "Model data file not found: $ModelDataPath"
}
if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    throw "Provider folder must exist before generation: $OutputDirectory"
}

$modelObject = Get-Content -LiteralPath $ModelDataPath -Raw | ConvertFrom-Json
$model = @{}
foreach ($property in $modelObject.PSObject.Properties) {
    $model[$property.Name] = $property.Value
}
if (-not $model.Id -or -not $model.Series -or -not $model.Kind) {
    throw "Model data must include Id, Series, and Kind: $ModelDataPath"
}
function Format-Number([double]$Value) {
    $Value.ToString('0.######', [Globalization.CultureInfo]::InvariantCulture)
}

function Add-Box {
    param(
        [System.Collections.Generic.List[string]]$Nodes,
        [string]$Name,
        [double]$X,
        [double]$Y,
        [double]$Z,
        [double]$W,
        [double]$H,
        [double]$D,
        [string]$Material
    )
    $index = $Nodes.Count
    $Nodes.Add("      <node id=`"part_$index`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate><scale>$(Format-Number $W) $(Format-Number $H) $(Format-Number $D)</scale><instance_geometry url=`"#box_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_$Material`"/></technique_common></bind_material></instance_geometry></node>")
}

function Add-StorageFurniture {
    param([System.Collections.Generic.List[string]]$Nodes, [hashtable]$Model, [string]$BodyMaterial)
    $w = $Model.W / 100.0
    $d = $Model.D / 100.0
    $h = $Model.H / 100.0
    $panel = 0.018
    $doorCount = if ($Model.ContainsKey('Doors')) { [Math]::Max(1, [int]$Model.Doors) } else { 0 }
    foreach ($side in @(-1, 1)) {
        Add-Box $Nodes 'Side panel' ($side * ($w / 2 - $panel / 2)) ($h / 2) 0 $panel $h $d $BodyMaterial
    }
    Add-Box $Nodes 'Top panel' 0 ($h - $panel / 2) 0 ($w - 2 * $panel) $panel $d $BodyMaterial
    Add-Box $Nodes 'Bottom panel' 0 ($panel / 2) 0 ($w - 2 * $panel) $panel $d $BodyMaterial
    Add-Box $Nodes 'Back panel' 0 ($h / 2) (-$d / 2 + $panel / 2) ($w - 2 * $panel) ($h - 2 * $panel) $panel $BodyMaterial
    $shelves = if ($Model.ContainsKey('Shelves')) { [int]$Model.Shelves } else { 0 }
    for ($i = 1; $i -le $shelves; $i++) {
        $y = $panel + ($h - 2 * $panel) * $i / ($shelves + 1)
        Add-Box $Nodes "Shelf $i" 0 $y 0 ($w - 2 * $panel) 0.016 ($d - 2 * $panel) $BodyMaterial
    }
    if ($doorCount -gt 0) {
        $doorW = ($w - 0.004) / $doorCount
        for ($i = 0; $i -lt $doorCount; $i++) {
            $x = -$w / 2 + $doorW / 2 + $i * $doorW
            Add-Box $Nodes "Door $i" $x ($h / 2) ($d / 2 - 0.01) ($doorW - 0.002) ($h - 0.01) 0.018 $BodyMaterial
        }
    }
    if ($Model.ContainsKey('Drawers')) {
        $count = [Math]::Max(1, [int]$Model.Drawers)
        $drawerH = ($h * 0.62) / $count
        for ($i = 0; $i -lt $count; $i++) {
            $y = $panel + $drawerH / 2 + $i * $drawerH
            Add-Box $Nodes "Drawer front $i" 0 $y ($d / 2 - 0.008) ($w - 2 * $panel) ($drawerH - 0.004) 0.018 $BodyMaterial
        }
    }
}

function Add-TableFurniture {
    param([System.Collections.Generic.List[string]]$Nodes, [hashtable]$Model, [string]$Material)
    $w = $Model.W / 100.0
    $d = $Model.D / 100.0
    $h = $Model.H / 100.0
    $top = [Math]::Min(0.04, $h * 0.07)
    $leg = [Math]::Max(0.035, [Math]::Min(0.07, $w * 0.045))
    Add-Box $Nodes 'Table top' 0 ($h - $top / 2) 0 $w $top $d $Material
    foreach ($xSide in @(-1, 1)) {
        foreach ($zSide in @(-1, 1)) {
            Add-Box $Nodes 'Table leg' ($xSide * ($w / 2 - $leg / 2 - 0.025)) (($h - $top) / 2) ($zSide * ($d / 2 - $leg / 2 - 0.025)) $leg ($h - $top) $leg $Material
        }
    }
    if ($Model.ContainsKey('Drawers') -and $Model.Drawers -gt 0) {
        Add-Box $Nodes 'Drawer unit' ($w * 0.3) ($h * 0.75) 0 ($w * 0.36) ($h * 0.24) ($d * 0.68) $Material
    }
}

function Add-ChairFurniture {
    param([System.Collections.Generic.List[string]]$Nodes, [hashtable]$Model, [string]$Material)
    $w = $Model.W / 100.0
    $d = $Model.D / 100.0
    $h = $Model.H / 100.0
    $seatH = [Math]::Min(0.1, $h * 0.12)
    $seatY = $h * 0.48
    $leg = 0.035
    Add-Box $Nodes 'Seat' 0 $seatY ($d * 0.08) ($w * 0.9) $seatH ($d * 0.82) $Material
    Add-Box $Nodes 'Backrest' 0 (($seatY + $h) / 2) (-$d * 0.34) ($w * 0.86) ($h - $seatY) 0.07 $Material
    foreach ($xSide in @(-1, 1)) {
        foreach ($zSide in @(-1, 1)) {
            Add-Box $Nodes 'Chair leg' ($xSide * ($w * 0.38)) ($seatY / 2) ($zSide * ($d * 0.34)) $leg $seatY $leg $Material
        }
        if ($Model.Arms) {
            Add-Box $Nodes 'Armrest' ($xSide * ($w * 0.44)) ($seatY + 0.12) ($d * 0.02) 0.04 0.24 ($d * 0.72) $Material
        }
    }
}

function Add-SofaFurniture {
    param([System.Collections.Generic.List[string]]$Nodes, [hashtable]$Model, [string]$Material)
    $w = $Model.W / 100.0
    $d = $Model.D / 100.0
    $h = $Model.H / 100.0
    $armW = if ($Model.Arms) { [Math]::Min(0.22, $w * 0.12) } else { 0.0 }
    $seatW = $w - 2 * $armW
    Add-Box $Nodes 'Sofa base' 0 ($h * 0.28) ($d * 0.04) ($w * 0.94) ($h * 0.34) ($d * 0.82) 'wood'
    Add-Box $Nodes 'Seat cushion' 0 ($h * 0.48) ($d * 0.12) ($seatW * 0.94) ($h * 0.2) ($d * 0.68) $Material
    Add-Box $Nodes 'Back cushion' 0 ($h * 0.75) (-$d * 0.29) ($seatW * 0.94) ($h * 0.5) 0.16 $Material
    foreach ($xSide in @(-1, 1)) {
        foreach ($zSide in @(-1, 1)) {
            Add-Box $Nodes 'Sofa foot' ($xSide * ($w * 0.42)) ($h * 0.05) ($zSide * ($d * 0.36)) 0.06 ($h * 0.1) 0.06 'wood'
        }
    }
    if ($armW -gt 0) {
        foreach ($side in @(-1, 1)) {
            Add-Box $Nodes 'Arm' ($side * ($w / 2 - $armW / 2)) ($h * 0.42) ($d * 0.02) $armW ($h * 0.64) ($d * 0.88) $Material
        }
    }
}

function Add-BedFurniture {
    param([System.Collections.Generic.List[string]]$Nodes, [hashtable]$Model, [string]$Material)
    $w = $Model.W / 100.0
    $d = $Model.D / 100.0
    $h = $Model.H / 100.0
    $railH = [Math]::Min(0.28, $h * 0.35)
    Add-Box $Nodes 'Bed base' 0 ($railH / 2) 0 ($w - 0.06) $railH ($d - 0.06) $Material
    Add-Box $Nodes 'Mattress' 0 ($railH + 0.11) 0 ($w - 0.1) 0.18 ($d - 0.1) 'fabric'
    Add-Box $Nodes 'Headboard' 0 (($h + $railH) / 2) (-$d / 2 + 0.025) $w (($h - $railH) * 0.9) 0.05 $Material
    foreach ($side in @(-1, 1)) {
        Add-Box $Nodes 'Side rail' ($side * ($w / 2 - 0.025)) ($railH / 2) 0 0.05 $railH ($d - 0.05) $Material
    }
}

function New-FamilyModel {
    param([hashtable]$Model, [string]$Path)
    $nodes = [System.Collections.Generic.List[string]]::new()
    $bodyMaterial = if ($Model.ContainsKey('Material')) { $Model.Material } else { 'wood' }
    switch ($Model.Kind) {
        { $_ -in @('cabinet','wardrobe','dresser','shelves') } {
            Add-StorageFurniture $nodes $Model $bodyMaterial
        }
        { $_ -in @('table','desk','kitchen','bath') } {
            if ($Model.Kind -in @('kitchen','bath')) {
                $cabinet = $Model.Clone()
                $cabinet.H = $Model.H - 4
                $cabinet.Doors = 2
                $cabinet.Shelves = 1
                Add-StorageFurniture $nodes $cabinet $bodyMaterial
                $topY = ($Model.H / 100) - 0.02
                Add-Box $nodes 'Worktop' 0 $topY 0 ($Model.W / 100) 0.04 ($Model.D / 100) 'white'
                if ($Model.Kind -eq 'bath') { Add-Box $nodes 'Sink basin' 0 (($Model.H / 100) - 0.02) 0 (($Model.W / 100) * 0.48) 0.03 (($Model.D / 100) * 0.45) 'glass' }
            } else {
                Add-TableFurniture $nodes $Model $bodyMaterial
            }
        }
        { $_ -in @('chair','office-chair') } { Add-ChairFurniture $nodes $Model $bodyMaterial }
        'armchair' { Add-ChairFurniture $nodes $Model $bodyMaterial }
        'sofa' { Add-SofaFurniture $nodes $Model $bodyMaterial }
        'ottoman' { Add-Box $nodes 'Ottoman body' 0 (($Model.H / 100) / 2) 0 (($Model.W / 100) * 0.94) (($Model.H / 100) * 0.92) (($Model.D / 100) * 0.94) $bodyMaterial }
        'bed' { Add-BedFurniture $nodes $Model $bodyMaterial }
        default { throw "Unknown furniture kind '$($Model.Kind)' for $($Model.Series)" }
    }
    $imageBlocks = @()
    $effectBlocks = @()
    $materialBlocks = @()
    foreach ($key in $materials.Keys) {
        $definition = $materials[$key]
        $transparency = if ($definition.Transparency) { '<transparent opaque="A_ONE"><color>1 1 1 0.35</color></transparent><transparency><float>0.35</float></transparency>' } else { '' }
        $effectBlocks += "    <effect id=`"fx_$key`"><profile_COMMON><technique sid=`"common`"><phong><ambient><color>0.18 0.18 0.18 1</color></ambient><diffuse><color>$($definition.Color)</color></diffuse><specular><color>$($definition.Specular)</color></specular><shininess><float>12</float></shininess>$transparency</phong></technique></profile_COMMON></effect>"
        $materialBlocks += "    <material id=`"mat_$key`" name=`"$key`"><instance_effect url=`"#fx_$key`"/></material>"
    }
    $name = [System.Security.SecurityElement]::Escape("$($Model.Series) representative furniture model")
    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>IKEA representative furniture generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_images></library_images>
  <library_effects>
$($effectBlocks -join "`n")
  </library_effects>
  <library_materials>
$($materialBlocks -join "`n")
  </library_materials>
  <library_geometries><geometry id="box_geometry" name="Furniture part"><mesh><source id="box_positions"><float_array id="box_positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#box_positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source><vertices id="box_vertices"><input semantic="POSITION" source="#box_positions"/></vertices><polylist count="6" material="surface_material"><input semantic="VERTEX" source="#box_vertices" offset="0"/><vcount>4 4 4 4 4 4</vcount><p>4 5 6 7 1 0 3 2 5 1 2 6 0 4 7 3 3 7 6 2 0 1 5 4</p></polylist></mesh></geometry></library_geometries>
  <library_visual_scenes><visual_scene id="family_scene" name="$name">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#family_scene"/></scene>
</COLLADA>
"@
    [System.IO.File]::WriteAllText($Path, $xml, [System.Text.UTF8Encoding]::new($false))
}

$fileName = "IKEA_$($model.Id)_rappresentativo.dae"
$filePath = Join-Path $OutputDirectory $fileName
New-FamilyModel -Model $model -Path $filePath
Write-Output "Generated representative model '$($model.Id)' to $filePath"