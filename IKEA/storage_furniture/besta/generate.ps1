param(
    [string]$OutputDirectory = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$ikeaRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
. (Join-Path $ikeaRoot '../_shared/read-provider-json.ps1')
$config = Read-ProviderJson (Join-Path $PSScriptRoot 'model.json')
$finishes = $config.finishes
$mainVariants = $config.mainVariants
$drawerVariants = $config.drawerVariants
$basicLooks = $config.basicLooks
$otherModels = $config.otherModels

function Format-Number([double]$Value) {
    return $Value.ToString('0.######', [Globalization.CultureInfo]::InvariantCulture)
}

function ConvertTo-FileSlug([string]$Value) {
    $normalized = $Value.Normalize([Text.NormalizationForm]::FormD)
    $withoutMarks = [regex]::Replace($normalized, '\p{Mn}', '')
    return [regex]::Replace($withoutMarks.ToLowerInvariant(), '[^a-z0-9]+', '-').Trim('-')
}

function New-FinishTexture {
    param([string]$Path, [hashtable]$Finish)

    $size = 256
    $bitmap = [System.Drawing.Bitmap]::new($size, $size)
    $base = $Finish.Base
    for ($y = 0; $y -lt $size; $y++) {
        for ($x = 0; $x -lt $size; $x++) {
            $wave = 0.0
            switch ($Finish.Pattern) {
                'wood' { $wave = 10 * [Math]::Sin($x * 0.10 + [Math]::Sin($y * 0.025) * 2.2) + 3 * [Math]::Sin($x * 0.33) }
                'fluted' { $wave = 5 * [Math]::Sin($x * 0.28) }
                'concrete' { $wave = ((($x * 17 + $y * 29) % 17) - 8) * 1.15 }
                'marble' { $wave = 12 * [Math]::Sin($x * 0.035 + $y * 0.018 + [Math]::Sin($y * 0.032) * 2) }
                'metal' { $wave = 4 * [Math]::Sin($x * 0.43) }
                'gloss' { $wave = 2 * [Math]::Sin(($x + $y) * 0.035) }
            }
            if ($Finish.Pattern -eq 'marble' -and ([Math]::Abs([Math]::Sin($x * 0.035 + $y * 0.018)) -gt 0.96)) { $wave -= 26 }
            $noise = ((($x * 7 + $y * 11) % 11) - 5) * 0.28
            $red = [Math]::Max(0, [Math]::Min(255, [int]($base[0] + $wave + $noise)))
            $green = [Math]::Max(0, [Math]::Min(255, [int]($base[1] + $wave + $noise)))
            $blue = [Math]::Max(0, [Math]::Min(255, [int]($base[2] + $wave + $noise)))
            $bitmap.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($red, $green, $blue))
        }
    }
    $bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
}

function Add-BoxNode {
    param([System.Collections.Generic.List[string]]$Nodes, [string]$Id, [string]$Name, [double]$X, [double]$Y, [double]$Z, [double]$Width, [double]$Height, [double]$Depth, [string]$Material)
    $Nodes.Add("      <node id=`"$Id`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate><scale>$(Format-Number $Width) $(Format-Number $Height) $(Format-Number $Depth)</scale><instance_geometry url=`"#box_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_$Material`"/></technique_common></bind_material></instance_geometry></node>")
}

function New-BestaModel {
    param([string]$Path, [hashtable]$Product, [hashtable]$Look, [string]$ProductName)

    $width = $Product.W / 100.0
    $height = $Product.H / 100.0
    $depth = $Product.D / 100.0
    $legHeight = $Product.Legs / 100.0
    $caseHeight = $height - $legHeight
    $board = 0.018
    $back = 0.003
    $frontDepth = if ($Product.FrontCols -gt 0) { 0.018 } else { 0.0 }
    $caseDepth = $depth - $frontDepth
    $caseZ = -$frontDepth / 2
    $frontZ = $depth / 2 - $frontDepth / 2
    $columns = $Product.Cols
    $nodes = [System.Collections.Generic.List[string]]::new()

    Add-BoxNode $nodes 'side_left' 'left side' (-$width / 2 + $board / 2) ($legHeight + $caseHeight / 2) $caseZ $board $caseHeight $caseDepth 'body'
    Add-BoxNode $nodes 'side_right' 'right side' ($width / 2 - $board / 2) ($legHeight + $caseHeight / 2) $caseZ $board $caseHeight $caseDepth 'body'
    Add-BoxNode $nodes 'top' 'top panel' 0 ($legHeight + $caseHeight - $board / 2) $caseZ ($width - 2 * $board) $board $caseDepth 'body'
    Add-BoxNode $nodes 'bottom' 'worktop bottom' 0 ($legHeight + $board / 2) $caseZ ($width - 2 * $board) $board $caseDepth 'body'
    Add-BoxNode $nodes 'back_panel' 'Schienale' 0 ($legHeight + $caseHeight / 2) (-$depth / 2 + $back / 2) ($width - 2 * $board) ($caseHeight - 2 * $board) $back 'body'

    $insideWidth = $width - 2 * $board - (($columns - 1) * $board)
    $bayWidth = $insideWidth / $columns
    for ($column = 1; $column -lt $columns; $column++) {
        $x = -$width / 2 + $board + ($column * $bayWidth) + (($column - 1) * $board) + ($board / 2)
        Add-BoxNode $nodes "divider_$column" "Divisorio $column" $x ($legHeight + $caseHeight / 2) $caseZ $board ($caseHeight - 2 * $board) $caseDepth 'body'
    }

    for ($shelf = 1; $shelf -le $Product.Shelves; $shelf++) {
        $y = $legHeight + ($caseHeight * $shelf / ($Product.Shelves + 1))
        for ($column = 0; $column -lt $columns; $column++) {
            $x = -$width / 2 + $board + ($column * ($bayWidth + $board)) + ($bayWidth / 2)
            Add-BoxNode $nodes "shelf_${column}_$shelf" "shelf $shelf vano $column" $x $y $caseZ $bayWidth $board $caseDepth 'body'
        }
    }

    if ($Product.FrontCols -gt 0 -and $Product.FrontRows -gt 0) {
        $frontCols = $Product.FrontCols
        $frontRows = $Product.FrontRows
        $gap = 0.003
        $frontWidth = ($width - (($frontCols + 1) * $gap)) / $frontCols
        $frontHeight = ($caseHeight - (($frontRows + 1) * $gap)) / $frontRows
        for ($row = 0; $row -lt $frontRows; $row++) {
            for ($column = 0; $column -lt $frontCols; $column++) {
                $x = -$width / 2 + $gap + ($column * ($frontWidth + $gap)) + ($frontWidth / 2)
                $y = $legHeight + $caseHeight - $gap - ($row * ($frontHeight + $gap)) - ($frontHeight / 2)
                $material = if ($Product.Style -eq 'glass' -and $row -eq 0) { 'glass' } else { 'front' }
                Add-BoxNode $nodes "front_${column}_$row" "front panel $($row + 1)-$($column + 1)" $x $y $frontZ $frontWidth $frontHeight $frontDepth $material
            }
        }
    }

    if ($legHeight -gt 0) {
        $footWidth = 0.045
        $footDepth = 0.045
        foreach ($xSign in @(-1, 1)) {
            foreach ($zSign in @(-1, 1)) {
                $x = $xSign * ($width / 2 - 0.07)
                $z = $caseZ + ($zSign * ($caseDepth / 2 - 0.07))
                Add-BoxNode $nodes "foot_${xSign}_${zSign}" 'Piede Stubbarp' $x ($legHeight / 2) $z $footWidth $legHeight $footDepth 'legs'
            }
        }
    }

    $componentFinish = @{ body = $Look.Body; front = $Look.Front; legs = $Look.Legs; glass = 'vetro-trasparente' }
    $usedFinishes = @($componentFinish.Values | Select-Object -Unique)
    $imageBlocks = [System.Collections.Generic.List[string]]::new()
    $effectBlocks = [System.Collections.Generic.List[string]]::new()
    $materialBlocks = [System.Collections.Generic.List[string]]::new()
    foreach ($role in @('body','front','legs','glass')) {
        if ($role -eq 'legs' -and $legHeight -eq 0) { continue }
        if ($role -eq 'front' -and $Product.FrontCols -eq 0) { continue }
        if ($role -eq 'glass' -and $Product.Style -ne 'glass') { continue }
        $finishKey = $componentFinish[$role]
        $finish = $finishes[$finishKey]
        $imageBlocks.Add("    <image id=`"img_$role`" name=`"$($finish.Name)`"><init_from>textures/$finishKey.png</init_from></image>")
        $transparency = if ($role -eq 'glass') { '<transparent opaque="A_ONE"><color>1 1 1 0.24</color></transparent><transparency><float>0.24</float></transparency>' } else { '' }
        $effectBlocks.Add("    <effect id=`"fx_$role`"><profile_COMMON><newparam sid=`"surface_$role`"><surface type=`"2D`"><init_from>img_$role</init_from></surface></newparam><newparam sid=`"sampler_$role`"><sampler2D><source>surface_$role</source><wrap_s>WRAP</wrap_s><wrap_t>WRAP</wrap_t><minfilter>LINEAR_MIPMAP_LINEAR</minfilter><magfilter>LINEAR</magfilter></sampler2D></newparam><technique sid=`"common`"><phong><ambient><color>0.18 0.18 0.18 1</color></ambient><diffuse><texture texture=`"sampler_$role`" texcoord=`"CHANNEL0`"/></diffuse><specular><color>0.06 0.06 0.06 1</color></specular><shininess><float>$(if ($finish.Pattern -eq 'gloss') {'34'} else {'4'})</float></shininess>$transparency</phong></technique></profile_COMMON></effect>")
        $materialBlocks.Add("    <material id=`"mat_$role`" name=`"$($finish.Name)`"><instance_effect url=`"#fx_$role`"/></material>")
    }

    $p = '4 0 5 1 6 2 7 3 1 0 0 1 3 2 2 3 5 0 1 1 2 2 6 3 0 0 4 1 7 2 3 3 3 0 7 1 6 2 2 3 0 0 1 1 5 2 4 3'
    $nodeXml = $nodes -join "`n"
    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>BESTA parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_images>
$($imageBlocks -join "`n")
  </library_images>
  <library_effects>
$($effectBlocks -join "`n")
  </library_effects>
  <library_materials>
$($materialBlocks -join "`n")
  </library_materials>
  <library_geometries><geometry id="box_geometry" name="panel"><mesh>
    <source id="box_positions"><float_array id="box_positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#box_positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>
    <source id="box_uv"><float_array id="box_uv_array" count="8">0 0 1 0 1 1 0 1</float_array><technique_common><accessor source="#box_uv_array" count="4" stride="2"><param name="S" type="float"/><param name="T" type="float"/></accessor></technique_common></source>
    <vertices id="box_vertices"><input semantic="POSITION" source="#box_positions"/></vertices>
    <polylist count="6" material="surface_material"><input semantic="VERTEX" source="#box_vertices" offset="0"/><input semantic="TEXCOORD" source="#box_uv" offset="1" set="0"/><vcount>4 4 4 4 4 4</vcount><p>$p</p></polylist>
  </mesh></geometry></library_geometries>
  <library_visual_scenes><visual_scene id="BESTA_scene" name="$ProductName">
$nodeXml
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#BESTA_scene"/></scene>
</COLLADA>
"@
    [System.IO.File]::WriteAllText($Path, $xml, [System.Text.UTF8Encoding]::new($false))
}

$textureDirectory = Join-Path $OutputDirectory 'textures'
New-Item -ItemType Directory -Force -Path $textureDirectory | Out-Null
foreach ($key in $finishes.Keys) {
    New-FinishTexture -Path (Join-Path $textureDirectory "$key.png") -Finish $finishes[$key]
}

$generated = 0
foreach ($variant in $mainVariants) {
    $look = @{ Body=$variant.Body; Front=$variant.Front; Legs=$variant.Legs }
    $name = "BESTA sideboard 120x42x74 cm - $($variant.Name) - art. $($variant.Sku)"
    $variantSlug = ConvertTo-FileSlug $variant.Name
    $fileName = "BESTA_$($mainProduct.Id)_$variantSlug-$($variant.Sku).dae"
    $path = Join-Path $OutputDirectory $fileName
    New-BestaModel -Path $path -Product $mainProduct -Look $look -ProductName $name
    $generated++
}

foreach ($product in $otherModels) {
    $lookSet = if ($product.Id -eq '180x42x74_cassetti') { $drawerVariants } else { $basicLooks }
    foreach ($look in $lookSet) {
        if ($product.Style -eq 'open') { $look = @{ Suffix=$look.Suffix; Label=$look.Label; Body=$look.Body; Front=$look.Body; Legs=$look.Legs } }
        $modelProduct = @{}
        foreach ($key in $product.Keys) { $modelProduct[$key] = $product[$key] }
        if ($look.Style) { $modelProduct.Style = $look.Style }
        $modelLook = @{ Body=$look.Body; Front=$look.Front; Legs=$look.Legs }
        $name = if ($look.Sku) { "$($product.Name) $($product.W)x$($product.D)x$($product.H) cm - $($look.Name) - art. $($look.Sku)" } else { "$($product.Name) $($product.W)x$($product.D)x$($product.H) cm - $($look.Label)" }
        $file = if ($look.Sku) { "BESTA_$($product.Id)_$(ConvertTo-FileSlug $look.Name)-$($look.Sku).dae" } else { "BESTA_$($product.Id)_$($look.Suffix).dae" }
        New-BestaModel -Path (Join-Path $OutputDirectory $file) -Product $modelProduct -Look $modelLook -ProductName $name
        $generated++
    }
}

Write-Output "Generated $generated BESTA models in $OutputDirectory"