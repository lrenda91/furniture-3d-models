param(
    [string]$OutputDirectory = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$ikeaRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
. (Join-Path $ikeaRoot '../_shared/read-provider-json.ps1')
$config = Read-ProviderJson (Join-Path $PSScriptRoot 'model.json')
$finishes = $config.finishes
$catalog = $config.catalog

function Format-Number([double]$Value) {
    return $Value.ToString('0.######', [Globalization.CultureInfo]::InvariantCulture)
}

function New-FinishTexture {
    param([string]$Path, [hashtable]$Finish)
    $size = 192
    $bitmap = [System.Drawing.Bitmap]::new($size, $size)
    try {
        for ($y=0; $y -lt $size; $y++) {
            for ($x=0; $x -lt $size; $x++) {
                $grain = if ($Finish.Wood) { 7*[Math]::Sin($x*0.095 + 1.7*[Math]::Sin($y*0.025)) + 2*[Math]::Sin($x*0.31) } else { 0 }
                $noise = ((($x*7 + $y*13) % 11) - 5) * 0.25
                $red = [Math]::Max(0,[Math]::Min(255,[int]($Finish.Base[0]+$grain+$noise)))
                $green = [Math]::Max(0,[Math]::Min(255,[int]($Finish.Base[1]+$grain+$noise)))
                $blue = [Math]::Max(0,[Math]::Min(255,[int]($Finish.Base[2]+$grain+$noise)))
                $bitmap.SetPixel($x,$y,[System.Drawing.Color]::FromArgb($red,$green,$blue))
            }
        }
        $bitmap.Save($Path,[System.Drawing.Imaging.ImageFormat]::Png)
    } finally { $bitmap.Dispose() }
}

function Add-BoxNode {
    param([System.Collections.Generic.List[string]]$Nodes,[string]$Id,[string]$Name,[double]$X,[double]$Y,[double]$Z,[double]$W,[double]$H,[double]$D,[string]$Material='body')
    $Nodes.Add("      <node id=`"$Id`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate><scale>$(Format-Number $W) $(Format-Number $H) $(Format-Number $D)</scale><instance_geometry url=`"#box_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_$Material`"><bind_vertex_input semantic=`"CHANNEL0`" input_semantic=`"TEXCOORD`" input_set=`"0`"/></instance_material></technique_common></bind_material></instance_geometry></node>")
}

function New-BillyModel {
    param([string]$Path,[hashtable]$Product,[string]$FinishKey,[hashtable]$Finish)
    $width=$Product.W/100.0; $depth=$Product.D/100.0; $height=$Product.H/100.0
    $board=0.018; $back=0.003; $nodes=[System.Collections.Generic.List[string]]::new()
    $units=if($Product.Units){$Product.Units}else{1}; $unitWidth=$width/$units
    $caseDepth=if($Product.Door){$depth-0.02}else{$depth}; $caseZ=if($Product.Door){-0.01}else{0}
    $mainHeight=if($Product.Extension){2.02}else{$height}
    if($Product.ShelfOnly){
        Add-BoxNode $nodes 'shelf' 'shelf supplementare' 0 ($height/2) 0 $width $height $depth $Product.ShelfOnly
    }else{
    for($unit=0;$unit -lt $units;$unit++){
        $center=-$width/2+$unitWidth*($unit+0.5)
        Add-BoxNode $nodes "side_left_$unit" 'left side' ($center-$unitWidth/2+$board/2) ($height/2) $caseZ $board $height $caseDepth
        Add-BoxNode $nodes "side_right_$unit" 'right side' ($center+$unitWidth/2-$board/2) ($height/2) $caseZ $board $height $caseDepth
        Add-BoxNode $nodes "top_$unit" 'top panel' $center ($height-$board/2) $caseZ ($unitWidth-2*$board) $board $caseDepth
        Add-BoxNode $nodes "bottom_$unit" 'worktop bottom' $center ($board/2) $caseZ ($unitWidth-2*$board) $board $caseDepth
        Add-BoxNode $nodes "back_$unit" 'Schienale' $center ($height/2) ($caseZ-$caseDepth/2+$back/2) ($unitWidth-2*$board) ($height-2*$board) $back
        for ($shelf=1; $shelf -le $Product.Shelves; $shelf++) {
            $y=$board+($mainHeight-2*$board)*$shelf/($Product.Shelves+1)
            Add-BoxNode $nodes "shelf_${unit}_$shelf" "shelf $shelf" $center $y ($caseZ+$back/2) ($unitWidth-2*$board) $board ($caseDepth-$back)
        }
        if($Product.Extension){
            Add-BoxNode $nodes "extension_divider_$unit" 'Base elemento top' $center ($mainHeight-$board/2) $caseZ ($unitWidth-2*$board) $board $caseDepth
        }
        if($Product.Door){
            $doorCount=[int]($unitWidth/0.4); $doorWidth=$unitWidth/$doorCount-0.004
            $doorHeight=if($height -gt 1.5){1.92}else{0.97}; $doorBottom=0.035; $doorZ=$depth/2-0.01
            for($door=0;$door -lt $doorCount;$door++){
                $doorX=$center-$unitWidth/2+($door+0.5)*($unitWidth/$doorCount)
                if($Product.Door -eq 'solid'){
                    Add-BoxNode $nodes "door_${unit}_$door" 'Anta OXBERG piena' $doorX ($doorBottom+$doorHeight/2) $doorZ $doorWidth $doorHeight 0.02
                }else{
                    $frame=if($Product.Door -eq 'hogbo'){0.02}else{0.04}; $glassBottom=if($Product.Door -eq 'mixed'){$doorBottom+$doorHeight*0.49}else{$doorBottom+$frame}; $glassTop=$doorBottom+$doorHeight-$frame
                    if($Product.Door -eq 'mixed'){Add-BoxNode $nodes "door_lower_${unit}_$door" 'panel bottom OXBERG' $doorX ($doorBottom+($glassBottom-$doorBottom)/2) $doorZ $doorWidth ($glassBottom-$doorBottom) 0.02}
                    foreach($sign in @(-1,1)){Add-BoxNode $nodes "door_frame_${unit}_${door}_$sign" 'Cornice OXBERG' ($doorX+$sign*($doorWidth/2-$frame/2)) (($glassBottom+$glassTop)/2) $doorZ $frame ($glassTop-$glassBottom) 0.02}
                    Add-BoxNode $nodes "door_top_${unit}_$door" 'Cornice top' $doorX ($doorBottom+$doorHeight-$frame/2) $doorZ $doorWidth $frame 0.02
                    if($Product.Door -in @('glass','hogbo')){Add-BoxNode $nodes "door_bottom_${unit}_$door" 'Cornice bottom' $doorX ($doorBottom+$frame/2) $doorZ $doorWidth $frame 0.02}
                    Add-BoxNode $nodes "door_glass_${unit}_$door" 'glass OXBERG' $doorX (($glassBottom+$glassTop)/2) $doorZ ($doorWidth-2*$frame) ($glassTop-$glassBottom) 0.004 'glass'
                }
            }
        }
    }
    }
    $name="BILLY $($Product.Id) $($Product.W)x$($Product.D)x$($Product.H) cm $($Finish.Name)"
    $xml=@"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>BILLY parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_images><image id="img_body" name="$($Finish.Name)"><init_from>textures/$FinishKey.png</init_from></image></library_images>
    <library_effects><effect id="fx_body"><profile_COMMON><newparam sid="surface_body"><surface type="2D"><init_from>img_body</init_from></surface></newparam><newparam sid="sampler_body"><sampler2D><source>surface_body</source></sampler2D></newparam><technique sid="common"><lambert><diffuse><texture texture="sampler_body" texcoord="CHANNEL0"/></diffuse></lambert></technique></profile_COMMON></effect><effect id="fx_glass"><profile_COMMON><technique sid="common"><phong><diffuse><color>0.8 0.85 0.86 1</color></diffuse><transparent opaque="A_ONE"><color>1 1 1 0.4</color></transparent><transparency><float>1</float></transparency></phong></technique></profile_COMMON></effect></library_effects>
    <library_materials><material id="mat_body" name="$($Finish.Name)"><instance_effect url="#fx_body"/></material><material id="mat_glass" name="glass clear"><instance_effect url="#fx_glass"/></material></library_materials>
  <library_geometries><geometry id="box_geometry" name="panel"><mesh>
    <source id="positions"><float_array id="positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>
    <source id="uv"><float_array id="uv_array" count="8">0 0 1 0 1 1 0 1</float_array><technique_common><accessor source="#uv_array" count="4" stride="2"><param name="S" type="float"/><param name="T" type="float"/></accessor></technique_common></source>
    <vertices id="vertices"><input semantic="POSITION" source="#positions"/></vertices>
    <polylist count="6" material="surface_material"><input semantic="VERTEX" source="#vertices" offset="0"/><input semantic="TEXCOORD" source="#uv" offset="1" set="0"/><vcount>4 4 4 4 4 4</vcount><p>4 0 5 1 6 2 7 3 1 0 0 1 3 2 2 3 5 0 1 1 2 2 6 3 0 0 4 1 7 2 3 3 3 0 7 1 6 2 2 3 0 0 1 1 5 2 4 3</p></polylist>
  </mesh></geometry></library_geometries>
  <library_visual_scenes><visual_scene id="BILLY_scene" name="$name">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#BILLY_scene"/></scene>
</COLLADA>
"@
    [System.IO.File]::WriteAllText($Path,$xml,[System.Text.UTF8Encoding]::new($false))
}

$textureDirectory=Join-Path $OutputDirectory 'textures'
New-Item -ItemType Directory -Force -Path $textureDirectory | Out-Null
foreach ($key in $finishes.Keys) { New-FinishTexture (Join-Path $textureDirectory "$key.png") $finishes[$key] }
$files=[System.Collections.Generic.List[string]]::new()
foreach ($product in $catalog) {
    foreach ($finishKey in $product.Finishes) {
        $file="BILLY_$($product.Id)_$finishKey.dae"
        New-BillyModel (Join-Path $OutputDirectory $file) $product $finishKey $finishes[$finishKey]
        $files.Add($file)
    }
}
Write-Output "Generated $($files.Count) BILLY models in $OutputDirectory"