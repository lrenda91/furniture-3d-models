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
$height = $config.height
$depth = $config.depth
$board = $config.board
$backThickness = $config.backThickness
$frontThickness = $config.frontThickness
$frontZ = $depth / 2 - $frontThickness / 2
$nodes = [System.Collections.Generic.List[string]]::new()

Add-BoxNode $nodes 'side_left' 'left side brown-black' (-$width / 2 + $board / 2) ($height / 2) 0 $board ($height - 2 * $board) $depth 'body'
Add-BoxNode $nodes 'side_right' 'right side brown-black' ($width / 2 - $board / 2) ($height / 2) 0 $board ($height - 2 * $board) $depth 'body'
Add-BoxNode $nodes 'top' 'top panel' 0 ($height - $board / 2) 0 ($width - 2 * $board) $board $depth 'body'
Add-BoxNode $nodes 'bottom' 'bottom panel' 0 ($board / 2) 0 ($width - 2 * $board) $board $depth 'body'
Add-BoxNode $nodes 'back_panel' 'Schienale' 0 ($height / 2) (-$depth / 2 + $backThickness / 2) ($width - 2 * $board) ($height - 2 * $board) $backThickness 'body'

$drawerHeights = $config.drawerHeights
$drawerGap = $config.drawerGap
$drawerStackHeight = ($drawerHeights | Measure-Object -Sum).Sum + (($drawerHeights.Count - 1) * $drawerGap)
$drawerBottom = $board + (($height - 2 * $board - $drawerStackHeight) / 2)
$drawerWidth = $width - $config.drawerWidthInset
$grooveInset = $config.grooveInset
for ($drawer = 0; $drawer -lt $drawerHeights.Count; $drawer++) {
    $drawerHeight = $drawerHeights[$drawer]
    $drawerY = $drawerBottom + $drawerHeight / 2
    $drawerTop = $drawerBottom + $drawerHeight
    Add-BoxNode $nodes "drawer_front_$drawer" 'front panel drawer brown-black' 0 $drawerY $frontZ $drawerWidth $drawerHeight $frontThickness 'front'
    Add-BoxNode $nodes "drawer_gola_$drawer" 'Gola integrata drawer' 0 ($drawerTop - $grooveInset) ($frontZ + $frontThickness / 2 - 0.001) ($drawerWidth * 0.88) 0.006 0.002 'groove'
    $drawerBottom = $drawerTop + $drawerGap
}

foreach ($xSign in @(-1, 1)) {
    foreach ($zSign in @(-1, 1)) {
        $x = $xSign * ($width / 2 - $config.footOffset)
        $z = $zSign * ($depth / 2 - $config.footOffset)
        Add-BoxNode $nodes "foot_${xSign}_$zSign" 'Piedino in plastica black' $x $config.footHeight $z $config.footSize[0] $config.footSize[1] $config.footSize[2] 'foot'
    }
}

$effects = @'
    <effect id="fx_body"><profile_COMMON><technique sid="common"><lambert><diffuse><color>0.19 0.17 0.16 1</color></diffuse></lambert></technique></profile_COMMON></effect>
    <effect id="fx_front"><profile_COMMON><technique sid="common"><lambert><diffuse><color>0.21 0.19 0.18 1</color></diffuse></lambert></technique></profile_COMMON></effect>
    <effect id="fx_groove"><profile_COMMON><technique sid="common"><lambert><diffuse><color>0.08 0.075 0.07 1</color></diffuse></lambert></technique></profile_COMMON></effect>
    <effect id="fx_foot"><profile_COMMON><technique sid="common"><lambert><diffuse><color>0.045 0.045 0.045 1</color></diffuse></lambert></technique></profile_COMMON></effect>
'@
$materials = @'
    <material id="mat_body" name="panel brown-black"><instance_effect url="#fx_body"/></material>
    <material id="mat_front" name="front panel brown-black"><instance_effect url="#fx_front"/></material>
    <material id="mat_groove" name="Gola scura"><instance_effect url="#fx_groove"/></material>
    <material id="mat_foot" name="Plastica nera"><instance_effect url="#fx_foot"/></material>
'@

$boxFaces = '4 5 6 7 1 0 3 2 5 1 2 6 0 4 7 3 3 7 6 2 0 1 5 4'
$xml = @"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>ALEX parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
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
  <library_visual_scenes><visual_scene id="ALEX_scene" name="$($config.name)">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#ALEX_scene"/></scene>
</COLLADA>
"@

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$outputPath = Join-Path $OutputDirectory $config.outputFile
[System.IO.File]::WriteAllText($outputPath, $xml, [System.Text.UTF8Encoding]::new($false))
Write-Output "Generated $outputPath"