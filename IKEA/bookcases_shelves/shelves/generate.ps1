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

function New-ColladaModel {
    param([string]$Path, [string]$Name, [System.Collections.Generic.List[string]]$Nodes)

    $effects = @'
    <effect id="fx_frame"><profile_COMMON><technique sid="common"><phong><ambient><color>0.04 0.04 0.04 1</color></ambient><diffuse><color>0.025 0.025 0.025 1</color></diffuse><specular><color>0.14 0.14 0.14 1</color></specular><shininess><float>22</float></shininess></phong></technique></profile_COMMON></effect>
    <effect id="fx_board"><profile_COMMON><technique sid="common"><lambert><diffuse><color>0.19 0.15 0.13 1</color></diffuse></lambert></technique></profile_COMMON></effect>
    <effect id="fx_glass"><profile_COMMON><technique sid="common"><phong><ambient><color>0.26 0.3 0.31 1</color></ambient><diffuse><color>0.76 0.82 0.84 1</color></diffuse><specular><color>0.55 0.58 0.58 1</color></specular><shininess><float>90</float></shininess><transparent opaque="A_ONE"><color>1 1 1 0.35</color></transparent><transparency><float>0.35</float></transparency></phong></technique></profile_COMMON></effect>
    <effect id="fx_lack"><profile_COMMON><technique sid="common"><lambert><diffuse><color>0.16 0.14 0.13 1</color></diffuse></lambert></technique></profile_COMMON></effect>
'@
    $materials = @'
    <material id="mat_frame" name="black metal"><instance_effect url="#fx_frame"/></material>
    <material id="mat_board" name="panel brown-black"><instance_effect url="#fx_board"/></material>
    <material id="mat_glass" name="glass clear"><instance_effect url="#fx_glass"/></material>
    <material id="mat_lack" name="brown-black"><instance_effect url="#fx_lack"/></material>
'@
    $boxFaces = '4 5 6 7 1 0 3 2 5 1 2 6 0 4 7 3 3 7 6 2 0 1 5 4'
    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>IKEA shelf parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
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
  <library_visual_scenes><visual_scene id="SHELF_scene" name="$Name">
$($Nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#SHELF_scene"/></scene>
</COLLADA>
"@
    [System.IO.File]::WriteAllText($Path, $xml, [System.Text.UTF8Encoding]::new($false))
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

# VITTSJO: the top and bottom panels are dark, with four inner glass shelves.
$vittsjo = $config.vittsjo
$vittsjoWidth = $vittsjo.width
$vittsjoHeight = $vittsjo.height
$vittsjoDepth = $vittsjo.depth
$vittsjoFrame = $vittsjo.frame
$vittsjoGlass = $vittsjo.glass
$vittsjoNodes = [System.Collections.Generic.List[string]]::new()

foreach ($xSign in @(-1, 1)) {
    foreach ($zSign in @(-1, 1)) {
        $x = $xSign * ($vittsjoWidth / 2 - $vittsjoFrame / 2)
        $z = $zSign * ($vittsjoDepth / 2 - $vittsjoFrame / 2)
        Add-BoxNode $vittsjoNodes "post_${xSign}_$zSign" 'Montante metallico nero' $x ($vittsjoHeight / 2) $z $vittsjoFrame $vittsjoHeight $vittsjoFrame 'frame'
    }
}

Add-BoxNode $vittsjoNodes 'bottom_panel' 'Pannello inferiore marrone-nero' 0 $vittsjo.bottomPanelY 0 ($vittsjoWidth - $vittsjo.bottomPanelInset) $vittsjo.topPanelThickness ($vittsjoDepth - $vittsjo.bottomPanelInset) 'board'
Add-BoxNode $vittsjoNodes 'top_panel' 'Pannello superiore marrone-nero' 0 ($vittsjoHeight - $vittsjo.bottomPanelY) 0 ($vittsjoWidth - $vittsjo.topPanelInset) $vittsjo.topPanelThickness ($vittsjoDepth - $vittsjo.topPanelInset) 'board'

$vittsjoShelfY = $vittsjo.shelfY
for ($shelf = 0; $shelf -lt $vittsjoShelfY.Count; $shelf++) {
    $y = $vittsjoShelfY[$shelf]
    Add-BoxNode $vittsjoNodes "shelf_rail_front_$shelf" 'Supporto mensola frontale' 0 $y ($vittsjoDepth / 2 - $vittsjoFrame / 2) ($vittsjoWidth - 2 * $vittsjoFrame) $vittsjo.shelfRailHeight $vittsjoFrame 'frame'
    Add-BoxNode $vittsjoNodes "shelf_rail_back_$shelf" 'Supporto mensola posteriore' 0 $y (-$vittsjoDepth / 2 + $vittsjoFrame / 2) ($vittsjoWidth - 2 * $vittsjoFrame) $vittsjo.shelfRailHeight $vittsjoFrame 'frame'
    Add-BoxNode $vittsjoNodes "shelf_$shelf" 'Ripiano in vetro' 0 $y 0 $vittsjo.shelfWidth $vittsjoGlass $vittsjo.shelfDepth 'glass'
}

New-ColladaModel -Path (Join-Path $OutputDirectory $vittsjo.outputFile) -Name $vittsjo.displayName -Nodes $vittsjoNodes

# LACK vertical: one full-height back panel and seven evenly spaced shelves.
$lack = $config.lack
$lackWidth = $lack.width
$lackHeight = $lack.height
$lackDepth = $lack.depth
$lackBoard = $lack.board
$lackShelfThickness = $lack.shelfThickness
$lackNodes = [System.Collections.Generic.List[string]]::new()
Add-BoxNode $lackNodes 'back_panel' 'Montante verticale LACK' 0 ($lackHeight / 2) (-$lackDepth / 2 + $lackBoard / 2) $lackWidth $lackHeight $lackBoard 'lack'

$lackShelfCount = $lack.shelfCount
$lackShelfStep = ($lackHeight - $lackShelfThickness) / ($lackShelfCount - 1)
for ($shelf = 0; $shelf -lt $lackShelfCount; $shelf++) {
    $y = $lackShelfThickness / 2 + $shelf * $lackShelfStep
    Add-BoxNode $lackNodes "shelf_$shelf" 'Ripiano LACK marrone-nero' 0 $y 0 $lackWidth $lackShelfThickness $lackDepth 'lack'
}

New-ColladaModel -Path (Join-Path $OutputDirectory $lack.outputFile) -Name $lack.displayName -Nodes $lackNodes

Write-Output "Generated 2 IKEA models in $OutputDirectory"