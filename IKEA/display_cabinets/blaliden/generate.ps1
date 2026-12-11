param(
    [string]$OutputDirectory = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'

$ikeaRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
. (Join-Path $ikeaRoot '../_shared/read-provider-json.ps1')
$config = Read-ProviderJson (Join-Path $PSScriptRoot 'model.json')

function Format-Number([double]$Value) {
    return $Value.ToString('0.######', [Globalization.CultureInfo]::InvariantCulture)
}

function Add-BoxNode {
    param(
        [System.Collections.Generic.List[string]]$Nodes,
        [string]$Id,
        [string]$Name,
        [double]$X,
        [double]$Y,
        [double]$Z,
        [double]$Width,
        [double]$Height,
        [double]$Depth,
        [string]$Material
    )

    $Nodes.Add("      <node id=`"$Id`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate><scale>$(Format-Number $Width) $(Format-Number $Height) $(Format-Number $Depth)</scale><instance_geometry url=`"#box_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_$Material`"/></technique_common></bind_material></instance_geometry></node>")
}

$width = $config.width
$depth = $config.depth
$height = $config.height
$frameSize = $config.frameSize
$glassSize = $config.glassSize
$nodes = [System.Collections.Generic.List[string]]::new()

foreach ($xSign in @(-1, 1)) {
    foreach ($zSign in @(-1, 1)) {
        $x = $xSign * ($width / 2 - $frameSize / 2)
        $z = $zSign * ($depth / 2 - $frameSize / 2)
        Add-BoxNode $nodes "post_${xSign}_$zSign" 'steel upright black' $x ($height / 2) $z $frameSize $height $frameSize 'frame'
    }
}

$railHeights = @(($frameSize / 2), ($height - $frameSize / 2))
foreach ($y in $railHeights) {
    Add-BoxNode $nodes "front_rail_$y" 'front rail' 0 $y ($depth / 2 - $frameSize / 2) ($width - 2 * $frameSize) $frameSize $frameSize 'frame'
    Add-BoxNode $nodes "back_rail_$y" 'rear rail' 0 $y (-$depth / 2 + $frameSize / 2) ($width - 2 * $frameSize) $frameSize $frameSize 'frame'
    foreach ($xSign in @(-1, 1)) {
        $x = $xSign * ($width / 2 - $frameSize / 2)
        Add-BoxNode $nodes "side_rail_${xSign}_$y" 'rail laterale' $x $y 0 $frameSize $frameSize ($depth - 2 * $frameSize) 'frame'
    }
}

Add-BoxNode $nodes 'back_glass' 'back panel in glass' 0 ($height / 2) (-$depth / 2 + $glassSize / 2) ($width - 2 * $frameSize) ($height - 2 * $frameSize) $glassSize 'glass'
Add-BoxNode $nodes 'left_glass' 'panel laterale left in glass' (-$width / 2 + $glassSize / 2) ($height / 2) 0 $glassSize ($height - 2 * $frameSize) ($depth - 2 * $frameSize) 'glass'
Add-BoxNode $nodes 'right_glass' 'panel laterale right in glass' ($width / 2 - $glassSize / 2) ($height / 2) 0 $glassSize ($height - 2 * $frameSize) ($depth - 2 * $frameSize) 'glass'

$shelfCount = $config.shelfCount
$shelfPositions = [System.Collections.Generic.List[double]]::new()
$shelfPositions.Add($frameSize + $glassSize / 2)
for ($shelf = 1; $shelf -lt $shelfCount; $shelf++) {
    $shelfPositions.Add($frameSize + (($height - 2 * $frameSize) * $shelf / $shelfCount))
}
for ($shelf = 0; $shelf -lt $shelfCount; $shelf++) {
    Add-BoxNode $nodes "shelf_$shelf" 'shelf in glass' 0 $shelfPositions[$shelf] 0 ($width - 2 * $frameSize) $glassSize ($depth - 2 * $frameSize) 'shelf_glass'
}

$doorWidth = $width - 2 * $frameSize
$doorHeight = $height - 2 * $frameSize
$doorZ = $depth / 2 - $frameSize / 2
Add-BoxNode $nodes 'door_glass' 'Anta in glass' 0 ($height / 2) $doorZ $doorWidth $doorHeight $glassSize 'glass'
foreach ($xSign in @(-1, 1)) {
    $x = $xSign * ($width / 2 - $frameSize / 2)
    Add-BoxNode $nodes "door_stile_$xSign" 'Telaio anta' $x ($height / 2) ($depth / 2 - $frameSize / 2) $frameSize $doorHeight $frameSize 'frame'
}
foreach ($y in $railHeights) {
    Add-BoxNode $nodes "door_rail_$y" 'Telaio anta' 0 $y ($depth / 2 - $frameSize / 2) $doorWidth $frameSize $frameSize 'frame'
}

Add-BoxNode $nodes 'handle' 'Pomello black' ($width / 2 - 0.018) ($height * 0.53) ($depth / 2 - 0.018) 0.012 0.026 0.012 'frame'

$effects = @'
    <effect id="fx_frame"><profile_COMMON><technique sid="common"><phong><ambient><color>0.05 0.05 0.05 1</color></ambient><diffuse><color>0.035 0.035 0.035 1</color></diffuse><specular><color>0.12 0.12 0.12 1</color></specular><shininess><float>20</float></shininess></phong></technique></profile_COMMON></effect>
    <effect id="fx_glass"><profile_COMMON><technique sid="common"><phong><ambient><color>0.25 0.28 0.29 1</color></ambient><diffuse><color>0.75 0.82 0.84 1</color></diffuse><specular><color>0.5 0.5 0.5 1</color></specular><shininess><float>80</float></shininess><transparent opaque="A_ONE"><color>1 1 1 0.28</color></transparent><transparency><float>0.28</float></transparency></phong></technique></profile_COMMON></effect>
    <effect id="fx_shelf_glass"><profile_COMMON><technique sid="common"><phong><ambient><color>0.3 0.34 0.35 1</color></ambient><diffuse><color>0.72 0.82 0.84 1</color></diffuse><specular><color>0.65 0.68 0.68 1</color></specular><shininess><float>100</float></shininess><transparent opaque="A_ONE"><color>1 1 1 0.42</color></transparent><transparency><float>0.42</float></transparency></phong></technique></profile_COMMON></effect>
'@
$materials = @'
    <material id="mat_frame" name="steel black"><instance_effect url="#fx_frame"/></material>
    <material id="mat_glass" name="glass clear"><instance_effect url="#fx_glass"/></material>
    <material id="mat_shelf_glass" name="glass clear shelf"><instance_effect url="#fx_shelf_glass"/></material>
'@

$boxFaces = '4 5 6 7 1 0 3 2 5 1 2 6 0 4 7 3 3 7 6 2 0 1 5 4'
$xml = @"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>BLALIDEN parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_effects>
$effects
  </library_effects>
  <library_materials>
$materials
  </library_materials>
  <library_geometries><geometry id="box_geometry" name="panel"><mesh>
    <source id="box_positions"><float_array id="box_positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#box_positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>
    <vertices id="box_vertices"><input semantic="POSITION" source="#box_positions"/></vertices>
    <polylist count="6" material="surface_material"><input semantic="VERTEX" source="#box_vertices" offset="0"/><vcount>4 4 4 4 4 4</vcount><p>$boxFaces</p></polylist>
  </mesh></geometry></library_geometries>
    <library_visual_scenes><visual_scene id="BLALIDEN_scene" name="$($config.name)">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#BLALIDEN_scene"/></scene>
</COLLADA>
"@

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$outputPath = Join-Path $OutputDirectory $config.outputFile
[System.IO.File]::WriteAllText($outputPath, $xml, [System.Text.UTF8Encoding]::new($false))
Write-Output "Generated $outputPath"