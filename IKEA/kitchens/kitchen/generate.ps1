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

function Add-RotatedBoxNode {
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
        [double]$Angle,
        [string]$Material
    )

    $Nodes.Add("      <node id=`"$Id`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate><rotate>0 0 1 $(Format-Number $Angle)</rotate><scale>$(Format-Number $Width) $(Format-Number $Height) $(Format-Number $Depth)</scale><instance_geometry url=`"#box_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_$Material`"/></technique_common></bind_material></instance_geometry></node>")
}

$runWidth = $config.dimensions.runWidth
$topDepth = $config.dimensions.topDepth
$overallHeight = $config.dimensions.overallHeight
$counterThickness = $config.dimensions.counterThickness
$baseHeight = $config.dimensions.baseHeight
$toeHeight = $config.dimensions.toeHeight
$caseDepth = $config.dimensions.caseDepth
$caseZ = -($topDepth - $caseDepth) / 2
$baseWidth = $runWidth - $config.baseWidthInset
$baseCenter = $config.baseCenter
$counterY = $toeHeight + $baseHeight + $counterThickness / 2
$counterTop = $toeHeight + $baseHeight + $counterThickness
$upperBottom = $config.dimensions.upperBottom
$upperHeight = $overallHeight - $upperBottom
$upperDepth = $config.dimensions.upperDepth
$upperZ = -($topDepth - $upperDepth) / 2
$board = $config.dimensions.board
$frontDepth = $config.dimensions.frontDepth
$frontZ = $caseZ + $caseDepth / 2 + $frontDepth / 2
$nodes = [System.Collections.Generic.List[string]]::new()

# Base cabinets and plinth.
Add-BoxNode $nodes 'toe_kick' 'Zoccolo' $baseCenter ($toeHeight / 2) $caseZ $baseWidth $toeHeight $caseDepth 'kick'
Add-BoxNode $nodes 'base_case' 'Struttura basi' $baseCenter ($toeHeight + $baseHeight / 2) $caseZ $baseWidth $baseHeight $caseDepth 'body'
foreach ($x in $config.baseDividerX) {
    Add-BoxNode $nodes "base_divider_$x" 'Divisorio basi' $x ($toeHeight + $baseHeight / 2) $caseZ $board $baseHeight $caseDepth 'body'
}

$drawerModules = $config.drawerModules
foreach ($moduleIndex in 0..($drawerModules.Count - 1)) {
    $module = $drawerModules[$moduleIndex]
    $gap = $config.drawerGap
    $drawerHeight = ($baseHeight - (($module.Count + 1) * $gap)) / $module.Count
    for ($row = 0; $row -lt $module.Count; $row++) {
        $y = $toeHeight + $gap + $drawerHeight / 2 + $row * ($drawerHeight + $gap)
        Add-BoxNode $nodes "drawer_${moduleIndex}_$row" 'drawer tortora' $module.Center $y $frontZ ($module.Width - 2 * $gap) $drawerHeight $frontDepth 'front'
        $grooveY = $y + $drawerHeight / 2 - 0.012
        Add-BoxNode $nodes "gola_drawer_${moduleIndex}_$row" 'Gola drawer' $module.Center $grooveY ($frontZ + $frontDepth / 2 + 0.003) ($module.Width - 0.04) 0.008 0.006 'gola'
    }
}

$doorModules = $config.doorModules
foreach ($moduleIndex in 0..($doorModules.Count - 1)) {
    $module = $doorModules[$moduleIndex]
    $doorWidth = ($module.Width - ($module.Count + 1) * $config.doorGap) / $module.Count
    for ($door = 0; $door -lt $module.Count; $door++) {
        $x = $module.Center - $module.Width / 2 + $config.doorGap + $door * ($doorWidth + $config.doorGap) + $doorWidth / 2
        Add-BoxNode $nodes "base_door_${moduleIndex}_$door" 'Anta tortora' $x ($toeHeight + $baseHeight / 2) $frontZ $doorWidth ($baseHeight - 0.008) $frontDepth 'front'
    }
}

$gola = $config.gola
$golaY = $toeHeight + $baseHeight - $gola.heightBelowBaseTop
Add-BoxNode $nodes 'gola_right_run' 'Gola continua lato lavello-carrello' $gola.centerX $golaY ($frontZ + $frontDepth / 2 + $gola.zOffset) $gola.width $gola.height $gola.depth 'gola'

# Narrow pull-out trolley occupies the final 15 cm at the right end.
$trolley = $config.trolley
$trolleyCenter = $trolley.centerX
$trolleyZ = $trolley.centerZ
$trolleyDepth = $trolley.depth
foreach ($xSign in @(-1, 1)) {
    $x = $trolleyCenter + $xSign * $trolley.postOffsetX
    Add-BoxNode $nodes "trolley_post_$xSign" 'upright carrellino' $x $trolley.postY $trolleyZ $trolley.postSize[0] $trolley.postSize[1] $trolley.postSize[2] 'trolley_steel'
}
foreach ($tray in 0..($trolley.trayCount - 1)) {
    $trayY = $trolley.trayYStart + ($tray * $trolley.trayYStep)
    Add-BoxNode $nodes "trolley_tray_$tray" 'Cestello carrellino' $trolleyCenter $trayY $trolleyZ $trolley.traySize[0] $trolley.traySize[1] $trolleyDepth 'trolley_tray'
    foreach ($zSign in @(-1, 1)) {
        Add-BoxNode $nodes "trolley_rim_${tray}_$zSign" 'Bordo cestello' $trolleyCenter ($trayY + $trolley.rimYAboveTray) ($trolleyZ + $zSign * ($trolleyDepth / 2 - $trolley.rimZInset)) $trolley.traySize[0] $trolley.rimHeight $trolley.rimDepth 'trolley_steel'
    }
}
Add-BoxNode $nodes 'trolley_cover' 'panel nocciola carrellino' $trolleyCenter ($toeHeight + $baseHeight / 2) ($frontZ + $frontDepth / 2) $trolley.coverWidth $baseHeight $frontDepth 'walnut'
Add-BoxNode $nodes 'gola_trolley_cover' 'Gola panel carrellino' $trolleyCenter $golaY ($frontZ + $frontDepth + $gola.trolleyZOffset) $gola.trolleyWidth $gola.height $gola.depth 'gola'
foreach ($xSign in @(-1, 1)) {
    foreach ($zSign in @(-1, 1)) {
        $wheelX = $trolleyCenter + $xSign * $trolley.wheelXOffset
        $wheelZ = $trolleyZ + $zSign * $trolley.wheelZOffset
        Add-BoxNode $nodes "trolley_wheel_${xSign}_$zSign" 'Ruota carrellino' $wheelX $trolley.wheelY $wheelZ $trolley.wheelSize[0] $trolley.wheelSize[1] $trolley.wheelSize[2] 'trolley_dark'
    }
}

# Continuous worktop, backsplash and subtle tile joints.
Add-BoxNode $nodes 'countertop' 'worktop kitchen light, profondita 70 cm' 0 $counterY 0 $runWidth $counterThickness $topDepth 'counter'
$splashBottom = $counterTop + 0.02
$splashHeight = $upperBottom - $splashBottom
Add-BoxNode $nodes 'backsplash' 'Alzata paraschizzi' 0 ($splashBottom + $splashHeight / 2) (-$topDepth / 2 + 0.005) $runWidth $splashHeight 0.01 'tile'
$tile = $config.tile
for ($joint = 0; $joint -lt $tile.xCount; $joint++) {
    $x = $tile.xStart + $tile.xStep * $joint
    Add-BoxNode $nodes "tile_joint_x_$([Math]::Round(($x + $runWidth / 2) * 100))" 'Fuga piastrella' $x ($splashBottom + $splashHeight / 2) (-$topDepth / 2 + $tile.zOffset) $tile.xJointWidth $splashHeight $tile.xJointDepth 'grout'
}
for ($y = $splashBottom + $tile.yStartOffset; $y -lt $upperBottom; $y += $tile.yStep) {
    Add-BoxNode $nodes "tile_joint_y_$([Math]::Round($y * 100))" 'Fuga piastrella' 0 $y (-$topDepth / 2 + $tile.zOffset) $runWidth $tile.yJointHeight $tile.xJointDepth 'grout'
}

# Upper cabinets: walnut doors at both ends and an open light niche in the center.
$upperCenterY = $upperBottom + $upperHeight / 2
$upper = $config.upper
foreach ($center in $upper.cabinetCenters) {
    Add-BoxNode $nodes "upper_case_$center" 'Pensile effect walnut' $center $upperCenterY $upperZ $upper.cabinetWidth $upperHeight $upperDepth 'walnut'
    for ($door = 0; $door -lt $upper.doorCountPerCabinet; $door++) {
        $doorCenterX = $center + $upper.doorOffsetsX[$door]
        $doorWidth = $upper.doorWidth
        Add-BoxNode $nodes "upper_door_$($center)_$door" 'Anta pensile effect walnut' $doorCenterX $upperCenterY ($upperZ + $upperDepth / 2 + $upper.doorFaceOffset) $doorWidth ($upperHeight - $upper.doorHeightInset) $upper.doorDepth 'walnut'
        $grainCount = [int][Math]::Floor($doorWidth / $upper.grainSpacing)
        for ($grain = 0; $grain -lt $grainCount; $grain++) {
            $grainX = $doorCenterX - $doorWidth / 2 + ($grain + 0.5) * ($doorWidth / $grainCount)
            Add-BoxNode $nodes "grain_$($center)_${door}_$grain" 'Venatura verticale' $grainX $upperCenterY ($upperZ + $upperDepth / 2 + $upper.doorFaceOffset + 0.01) $upper.grainWidth ($upperHeight - $upper.grainHeightInset) $upper.grainDepth 'walnut_grain'
        }
    }
}
Add-BoxNode $nodes 'niche_back' 'Fondo nicchia light' 0 $upperCenterY ($upperZ - $upperDepth / 2 + $upper.nicheBackZOffset) $upper.nicheWidth ($upperHeight - $upper.doorHeightInset) $upper.nicheBackDepth 'niche'
foreach ($shelfIndex in 1..$upper.shelfCount) {
    $y = $upperBottom + $upperHeight * $shelfIndex / ($upper.shelfCount + 1)
    Add-BoxNode $nodes "niche_shelf_$shelfIndex" 'shelf nicchia' 0 $y $upperZ $upper.nicheWidth $upper.shelfThickness ($upperDepth - $upper.shelfDepthInset) 'niche'
}

# Cooktop and double sink based on the reference image.
Add-BoxNode $nodes 'cooktop' 'worktop cottura ceramica chiara' $config.cooktop.x ($counterTop + $config.cooktop.yAboveCounter) $config.cooktop.z $config.cooktop.size[0] $config.cooktop.size[1] $config.cooktop.size[2] 'appliance'
foreach ($burner in $config.cooktop.burners) {
    $x = $burner.x
    $z = $burner.z
    Add-BoxNode $nodes "burner_${x}_$z" 'Zona cottura' $x ($counterTop + $config.cooktop.burnerYAboveCounter) $z $config.cooktop.burnerSize[0] $config.cooktop.burnerSize[1] $config.cooktop.burnerSize[2] 'burner'
    Add-BoxNode $nodes "burner_center_${x}_$z" 'Centro zona cottura' $x ($counterTop + $config.cooktop.burnerCenterYAboveCounter) $z $config.cooktop.burnerCenterSize[0] $config.cooktop.burnerCenterSize[1] $config.cooktop.burnerCenterSize[2] 'steel'
}

$sink = $config.sink
Add-BoxNode $nodes 'sink_rim' 'Bordo lavello con scolapiatti' $sink.rim.x ($counterTop + $sink.rim.yAboveCounter) $sink.rim.z $sink.rim.size[0] $sink.rim.size[1] $sink.rim.size[2] 'steel'
Add-BoxNode $nodes 'sink_basin' 'Vasca lavello' $sink.basin.x ($counterTop + $sink.basin.yAboveCounter) $sink.basin.z $sink.basin.size[0] $sink.basin.size[1] $sink.basin.size[2] 'sink'
$drainer = $sink.drainer
$drainerX = $drainer.x
$drainerY = $counterTop + $drainer.yAboveCounter
$drainerAngle = $drainer.angle
Add-RotatedBoxNode $nodes 'sink_drainer' 'Scolapiatti inclinato' $drainerX $drainerY $drainer.z $drainer.size[0] $drainer.size[1] $drainer.size[2] $drainerAngle 'steel'
for ($ridge = 0; $ridge -lt $drainer.ridgeCount; $ridge++) {
    $ridgeX = $drainerX + $drainer.ridgeStartXOffset + ($ridge * $drainer.ridgeStepX)
    Add-RotatedBoxNode $nodes "drainer_ridge_$ridge" 'Rilievo scolapiatti' $ridgeX ($drainerY + $drainer.ridgeYAboveDrainer) $drainer.z $drainer.ridgeSize[0] $drainer.ridgeSize[1] $drainer.ridgeSize[2] $drainerAngle 'steel'
}
$faucet = $sink.faucet
Add-BoxNode $nodes 'faucet_base' 'Base rubinetto' $faucet.base[0] ($counterTop + $faucet.base[1]) $faucet.base[2] $faucet.base[3] $faucet.base[4] $faucet.base[5] 'steel'
Add-BoxNode $nodes 'faucet_stem' 'upright rubinetto' $faucet.stem[0] ($counterTop + $faucet.stem[1]) $faucet.stem[2] $faucet.stem[3] $faucet.stem[4] $faucet.stem[5] 'steel'
Add-BoxNode $nodes 'faucet_spout' 'Bocca rubinetto' $faucet.spout[0] ($counterTop + $faucet.spout[1]) $faucet.spout[2] $faucet.spout[3] $faucet.spout[4] $faucet.spout[5] 'steel'

$materialColors = $config.materials
$effectBlocks = [System.Collections.Generic.List[string]]::new()
$materialBlocks = [System.Collections.Generic.List[string]]::new()
foreach ($role in $materialColors.Keys) {
    $color = $materialColors[$role]
    $rgba = "$(Format-Number ($color[0] / 255.0)) $(Format-Number ($color[1] / 255.0)) $(Format-Number ($color[2] / 255.0)) 1"
    $effectBlocks.Add("    <effect id=`"fx_$role`"><profile_COMMON><technique sid=`"common`"><lambert><diffuse><color>$rgba</color></diffuse></lambert></technique></profile_COMMON></effect>")
    $materialBlocks.Add("    <material id=`"mat_$role`" name=`"$role`"><instance_effect url=`"#fx_$role`"/></material>")
}

$boxFaces = '4 5 6 7 1 0 3 2 5 1 2 6 0 4 7 3 3 7 6 2 0 1 5 4'
$xml = @"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>Kitchen facade parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_effects>
$($effectBlocks -join "`n")
  </library_effects>
  <library_materials>
$($materialBlocks -join "`n")
  </library_materials>
  <library_geometries><geometry id="box_geometry" name="panel"><mesh>
    <source id="box_positions"><float_array id="box_positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#box_positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>
    <vertices id="box_vertices"><input semantic="POSITION" source="#box_positions"/></vertices>
    <polylist count="6" material="surface_material"><input semantic="VERTEX" source="#box_vertices" offset="0"/><vcount>4 4 4 4 4 4</vcount><p>$boxFaces</p></polylist>
  </mesh></geometry></library_geometries>
    <library_visual_scenes><visual_scene id="KITCHEN_scene" name="$($config.sceneName)">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#KITCHEN_scene"/></scene>
</COLLADA>
"@

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$outputPath = Join-Path $OutputDirectory $config.outputFile
[System.IO.File]::WriteAllText($outputPath, $xml, [System.Text.UTF8Encoding]::new($false))
Write-Output "Generated $outputPath"