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

function New-Texture {
    param([string]$Path, [hashtable]$Finish)
    $size = 192
    $bitmap = [System.Drawing.Bitmap]::new($size, $size)
    $base = $Finish.Base
    for ($y=0; $y -lt $size; $y++) {
        for ($x=0; $x -lt $size; $x++) {
            $grain=0.0
            switch ($Finish.Pattern) {
                'wood' { $grain=10*[Math]::Sin($x*0.095+[Math]::Sin($y*0.022)*2)+2.5*[Math]::Sin($x*0.31) }
                'metal' { $grain=3*[Math]::Sin($x*0.38) }
                'glass' { $grain=2*[Math]::Sin(($x+$y)*0.03) }
                'marble' { $grain=10*[Math]::Sin($x*0.04+$y*0.018+[Math]::Sin($y*0.027)) }
                'wood-dark' { $grain=8*[Math]::Sin($x*0.08+[Math]::Sin($y*0.025)*2) }
            }
            $noise=((($x*7+$y*13)%11)-5)*0.3
            $r=[Math]::Max(0,[Math]::Min(255,[int]($base[0]+$grain+$noise)))
            $g=[Math]::Max(0,[Math]::Min(255,[int]($base[1]+$grain+$noise)))
            $b=[Math]::Max(0,[Math]::Min(255,[int]($base[2]+$grain+$noise)))
            $bitmap.SetPixel($x,$y,[System.Drawing.Color]::FromArgb($r,$g,$b))
        }
    }
    $bitmap.Save($Path,[System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
}

function Add-Box {
    param([System.Collections.Generic.List[string]]$Nodes,[string]$Id,[string]$Name,[double]$X,[double]$Y,[double]$Z,[double]$W,[double]$H,[double]$D,[string]$Material)
    $Nodes.Add("      <node id=`"$Id`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate><scale>$(Format-Number $W) $(Format-Number $H) $(Format-Number $D)</scale><instance_geometry url=`"#box_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_$Material`"/></technique_common></bind_material></instance_geometry></node>")
}

function New-VitrineModel {
    param([hashtable]$Product,[hashtable]$Variant,[string]$OutputPath)
    $w=$Product.W/100.0;$d=$Product.D/100.0;$h=$Product.H/100.0
    $frame=if($Product.Family -eq 'metal'){0.012}else{0.018}
    $panel=if($Product.Family -eq 'metal'){0.004}else{0.012}
    $shelf=if($Product.Family -eq 'metal'){0.005}else{0.016}
    $plinth=if($Product.ContainsKey('Plinth')){$Product.Plinth/100.0}else{0.0}
    $bodyH=$h-$plinth
    $nodes=[System.Collections.Generic.List[string]]::new()
    $bodyMat='body';$frameMat='frame';$frontMat='glass'

    if($Product.Family -eq 'metal'){
        foreach($xs in @(-1,1)){foreach($zs in @(-1,1)){Add-Box $nodes "post_${xs}_$zs" 'upright metallico' ($xs*($w/2-$frame/2)) ($bodyH/2+$plinth) ($zs*($d/2-$frame/2)) $frame $bodyH $frame $frameMat}}
        foreach($y in @(($plinth+$frame/2),($bodyH+$plinth-$frame/2))){
            foreach($zs in @(-1,1)){Add-Box $nodes "rail_z_${y}_$zs" 'rail top/bottom' 0 $y ($zs*($d/2-$frame/2)) ($w-2*$frame) $frame $frame $frameMat}
            foreach($xs in @(-1,1)){Add-Box $nodes "rail_x_${y}_$xs" 'rail laterale' ($xs*($w/2-$frame/2)) $y 0 $frame $frame ($d-2*$frame) $frameMat}
        }
        Add-Box $nodes 'back_panel' 'back panel' 0 ($bodyH/2+$plinth) (-$d/2+$panel/2) ($w-2*$frame) ($bodyH-2*$frame) $panel $bodyMat
        if($Product.SideGlass){foreach($xs in @(-1,1)){Add-Box $nodes "side_glass_$xs" 'Fianco in glass' ($xs*($w/2-$panel/2)) ($bodyH/2+$plinth) 0 $panel ($bodyH-2*$frame) ($d-2*$frame) 'glass'}}
    }else{
        Add-Box $nodes 'side_left' 'left side' (-$w/2+$panel/2) ($bodyH/2+$plinth) 0 $panel $bodyH $d $bodyMat
        Add-Box $nodes 'side_right' 'right side' ($w/2-$panel/2) ($bodyH/2+$plinth) 0 $panel $bodyH $d $bodyMat
        Add-Box $nodes 'top' 'top panel' 0 ($bodyH+$plinth-$panel/2) 0 ($w-2*$panel) $panel $d $bodyMat
        Add-Box $nodes 'bottom' 'worktop bottom' 0 ($plinth+$panel/2) 0 ($w-2*$panel) $panel $d $bodyMat
        Add-Box $nodes 'back_panel' 'Schienale' 0 ($bodyH/2+$plinth) (-$d/2+$panel/2) ($w-2*$panel) ($bodyH-2*$panel) $panel $bodyMat
    }
    if($plinth -gt 0){Add-Box $nodes 'plinth' 'Zoccolo' 0 ($plinth/2) 0 ($w-0.02) $plinth ($d-0.02) $bodyMat}
    for($i=1;$i -le $Product.Shelves;$i++){
        $y=$plinth+$frame+(($bodyH-2*$frame)*$i/($Product.Shelves+1))
        Add-Box $nodes "shelf_$i" 'shelf in glass' 0 $y 0 ($w-2*$frame) $shelf ($d-2*$frame) 'shelf_glass'
    }
    $doorCount=if($Product.ContainsKey('DoorCount')){$Product.DoorCount}else{1}
    $gap=0.002
    $doorW=($w-(($doorCount+1)*$gap))/$doorCount
    $doorH=$bodyH-2*$gap
    $doorZ=$d/2-$panel/2
    for($door=0;$door -lt $doorCount;$door++){
        $x=-$w/2+$gap+$door*($doorW+$gap)+$doorW/2
        if($Product.Door -eq 'wood-glass'){
            Add-Box $nodes "door_glass_$door" 'Anta in glass' $x ($bodyH/2+$plinth) ($doorZ-$panel*0.16) ($doorW-0.024) ($doorH-0.024) $panel 'glass'
            Add-Box $nodes "door_stile_l_$door" 'upright anta' ($x-$doorW/2+$frame/2) ($bodyH/2+$plinth) $doorZ $frame $doorH $frame $frameMat
            Add-Box $nodes "door_stile_r_$door" 'upright anta' ($x+$doorW/2-$frame/2) ($bodyH/2+$plinth) $doorZ $frame $doorH $frame $frameMat
        }else{
            Add-Box $nodes "door_$door" 'Anta in glass' $x ($bodyH/2+$plinth) $doorZ $doorW $doorH $panel $frontMat
        }
    }
    if($Product.ContainsKey('Drawers') -and $Product.Drawers -gt 0){
        $drawerH=($bodyH*0.28)/$Product.Drawers
        for($drawer=0;$drawer -lt $Product.Drawers;$drawer++){Add-Box $nodes "drawer_$drawer" 'front panel drawer' 0 ($plinth+$drawerH/2+$drawer*$drawerH) $doorZ ($w-2*$gap) ($drawerH-$gap) $panel $bodyMat}
    }
    if($Product.Light){Add-Box $nodes 'light_bar' 'Barra LED' 0 ($bodyH-$frame) ($d/2-$frame) ($w*0.7) 0.012 0.012 'light'}
    $roleFinishes=@{body=$Variant.Body;frame=$Variant.Frame;glass='vetro';shelf_glass='vetro';light='bianco'}
    $used=@('body','frame','glass','shelf_glass');if($Product.Light){$used+='light'}
    $images=[System.Collections.Generic.List[string]]::new();$effects=[System.Collections.Generic.List[string]]::new();$materials=[System.Collections.Generic.List[string]]::new()
    foreach($role in $used){$finishKey=$roleFinishes[$role];$finish=$finishes[$finishKey];$images.Add("    <image id=`"img_$role`" name=`"$($finish.Name)`"><init_from>textures/$finishKey.png</init_from></image>");$diffuse=if($role -in @('glass','shelf_glass')){'<color>0.72 0.82 0.84 1</color>'}else{"<texture texture=`"sampler_$role`" texcoord=`"CHANNEL0`"/>"};$effectTexture=if($role -in @('glass','shelf_glass')){''}else{"<newparam sid=`"surface_$role`"><surface type=`"2D`"><init_from>img_$role</init_from></surface></newparam><newparam sid=`"sampler_$role`"><sampler2D><source>surface_$role</source><wrap_s>WRAP</wrap_s><wrap_t>WRAP</wrap_t><minfilter>LINEAR_MIPMAP_LINEAR</minfilter><magfilter>LINEAR</magfilter></sampler2D></newparam>"};$alpha=if($role -eq 'glass'){'<transparent opaque="A_ONE"><color>1 1 1 0.22</color></transparent><transparency><float>0.22</float></transparency>'}elseif($role -eq 'shelf_glass'){'<transparent opaque="A_ONE"><color>1 1 1 0.4</color></transparent><transparency><float>0.4</float></transparency>'}else{''};$effects.Add("    <effect id=`"fx_$role`"><profile_COMMON>$effectTexture<technique sid=`"common`"><phong><ambient><color>0.18 0.18 0.18 1</color></ambient><diffuse>$diffuse</diffuse><specular><color>0.35 0.35 0.35 1</color></specular><shininess><float>$(if($role -eq 'glass' -or $role -eq 'shelf_glass'){'70'}else{'6'})</float></shininess>$alpha</phong></technique></profile_COMMON></effect>");$materials.Add("    <material id=`"mat_$role`" name=`"$($finish.Name) $role`"><instance_effect url=`"#fx_$role`"/></material>")}
    $p='4 0 5 1 6 2 7 3 1 0 0 1 3 2 2 3 5 0 1 1 2 2 6 3 0 0 4 1 7 2 3 3 3 0 7 1 6 2 2 3 0 0 1 1 5 2 4 3'
    $name="$($Product.Name) art. $($Variant.Sku)"
    $xml=@"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>display_cabinets IKEA parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_images>
$($images -join "`n")
  </library_images>
  <library_effects>
$($effects -join "`n")
  </library_effects>
  <library_materials>
$($materials -join "`n")
  </library_materials>
  <library_geometries><geometry id="box_geometry" name="panel"><mesh><source id="box_positions"><float_array id="box_positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#box_positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source><source id="box_uv"><float_array id="box_uv_array" count="8">0 0 1 0 1 1 0 1</float_array><technique_common><accessor source="#box_uv_array" count="4" stride="2"><param name="S" type="float"/><param name="T" type="float"/></accessor></technique_common></source><vertices id="box_vertices"><input semantic="POSITION" source="#box_positions"/></vertices><polylist count="6" material="surface_material"><input semantic="VERTEX" source="#box_vertices" offset="0"/><input semantic="TEXCOORD" source="#box_uv" offset="1" set="0"/><vcount>4 4 4 4 4 4</vcount><p>$p</p></polylist></mesh></geometry></library_geometries>
  <library_visual_scenes><visual_scene id="VITRINE_scene" name="$name">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#VITRINE_scene"/></scene>
</COLLADA>
"@
    $xml=$xml.Replace('<init_from>textures/','<init_from>../textures/')
    [System.IO.File]::WriteAllText($OutputPath,$xml,[System.Text.UTF8Encoding]::new($false))
}





function Format-Number([double]$Value) { return $Value.ToString('0.######',[Globalization.CultureInfo]::InvariantCulture) }

function New-Texture {
    param([string]$Path,[hashtable]$Finish)
    $bitmap=[System.Drawing.Bitmap]::new(192,192);$base=$Finish.Base
    for($y=0;$y -lt 192;$y++){for($x=0;$x -lt 192;$x++){$grain=0.0;switch($Finish.Pattern){'metal'{$grain=2*[Math]::Sin($x*0.35)}'wood'{$grain=8*[Math]::Sin($x*0.09+[Math]::Sin($y*0.02)*2)}'stone'{$grain=5*[Math]::Sin($x*0.08+[Math]::Sin($y*0.04))}};$noise=((($x*7+$y*11)%9)-4)*0.25;$r=[Math]::Max(0,[Math]::Min(255,[int]($base[0]+$grain+$noise)));$g=[Math]::Max(0,[Math]::Min(255,[int]($base[1]+$grain+$noise)));$b=[Math]::Max(0,[Math]::Min(255,[int]($base[2]+$grain+$noise)));$bitmap.SetPixel($x,$y,[System.Drawing.Color]::FromArgb($r,$g,$b))}}
    $bitmap.Save($Path,[System.Drawing.Imaging.ImageFormat]::Png);$bitmap.Dispose()
}

function Add-Box {
    param([System.Collections.Generic.List[string]]$Nodes,[string]$Id,[string]$Name,[double]$X,[double]$Y,[double]$Z,[double]$W,[double]$H,[double]$D,[string]$Material)
    $Nodes.Add("      <node id=`"$Id`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate><scale>$(Format-Number $W) $(Format-Number $H) $(Format-Number $D)</scale><instance_geometry url=`"#box_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_$Material`"/></technique_common></bind_material></instance_geometry></node>")
}

function New-BoxCabinet {
    param([System.Collections.Generic.List[string]]$Nodes,[hashtable]$Product,[hashtable]$Variant)
    $w=$Product.W/100.0;$d=$Product.D/100.0;$h=$Product.H/100.0;$panel=if($Product.Family -eq 'wood'){0.018}else{0.012};$glass=0.004;$frame=if($Product.Family -eq 'wood'){0.018}else{0.012};$plinth=if($Product.ContainsKey('Plinth')){$Product.Plinth/100}else{0.0};$bodyH=$h-$plinth;$depthBack=0.004
    if($Product.Family -eq 'metal'){
        foreach($xs in @(-1,1)){foreach($zs in @(-1,1)){Add-Box $Nodes "post_${xs}_$zs" 'Montante metallico' ($xs*($w/2-$frame/2)) ($bodyH/2+$plinth) ($zs*($d/2-$frame/2)) $frame $bodyH $frame 'frame'}}
        foreach($y in @(($plinth+$frame/2),($bodyH+$plinth-$frame/2))){foreach($zs in @(-1,1)){Add-Box $Nodes "rail_${y}_$zs" 'Traverso metallico' 0 $y ($zs*($d/2-$frame/2)) ($w-2*$frame) $frame $frame 'frame'}}
        Add-Box $Nodes 'back' 'Pannello posteriore' 0 ($bodyH/2+$plinth) (-$d/2+$depthBack/2) ($w-2*$frame) ($bodyH-2*$frame) $depthBack 'body'
        if($Product.SideGlass){foreach($xs in @(-1,1)){Add-Box $Nodes "side_glass_$xs" 'Fianco in vetro' ($xs*($w/2-$glass/2)) ($bodyH/2+$plinth) 0 $glass ($bodyH-2*$frame) ($d-2*$frame) 'glass'}}
    }else{
        Add-Box $Nodes 'side_l' 'Fianco' (-$w/2+$panel/2) ($bodyH/2+$plinth) 0 $panel $bodyH $d 'body';Add-Box $Nodes 'side_r' 'Fianco' ($w/2-$panel/2) ($bodyH/2+$plinth) 0 $panel $bodyH $d 'body'
        Add-Box $Nodes 'top' 'Piano superiore' 0 ($bodyH+$plinth-$panel/2) 0 ($w-2*$panel) $panel $d 'body';Add-Box $Nodes 'bottom' 'Piano inferiore' 0 ($plinth+$panel/2) 0 ($w-2*$panel) $panel $d 'body'
        Add-Box $Nodes 'back' 'Schienale' 0 ($bodyH/2+$plinth) (-$d/2+$depthBack/2) ($w-2*$panel) ($bodyH-2*$panel) $depthBack 'body'
    }
    if($plinth -gt 0){Add-Box $Nodes 'plinth' 'Zoccolo' 0 ($plinth/2) 0 ($w-0.02) $plinth ($d-0.02) 'body'}
    for($s=1;$s -le $Product.Shelves;$s++){$y=$plinth+($bodyH*$s/($Product.Shelves+1));$shelfMat=if($Product.Family -eq 'metal'){'shelf_glass'}else{'shelf_glass'};Add-Box $Nodes "shelf_$s" 'Ripiano in vetro' 0 $y 0 ($w-2*$frame) 0.005 ($d-2*$frame) $shelfMat}
    $doorCount=if($Product.ContainsKey('DoorCount')){$Product.DoorCount}else{1};$gap=0.003;$doorW=($w-(($doorCount+1)*$gap))/$doorCount;$doorH=$bodyH-2*$gap;$doorZ=$d/2-$glass/2
    for($door=0;$door -lt $doorCount;$door++){$x=-$w/2+$gap+$door*($doorW+$gap)+$doorW/2;Add-Box $Nodes "door_$door" 'Anta in vetro' $x ($bodyH/2+$plinth) $doorZ $doorW $doorH $glass 'glass';if($Product.Door -eq 'wood-glass'){Add-Box $Nodes "door_frame_$door" 'Cornice anta' $x ($bodyH/2+$plinth) ($doorZ-$glass/2) ($doorW-0.02) ($doorH-0.02) 0.008 'frame'}}
    if($Product.ContainsKey('Drawers') -and $Product.Drawers -gt 0){$dh=$bodyH*0.24/$Product.Drawers;for($j=0;$j -lt $Product.Drawers;$j++){Add-Box $Nodes "drawer_$j" 'Frontale cassetto' 0 ($plinth+$dh/2+$j*$dh) $doorZ ($w-0.02) ($dh-0.003) $glass 'body'}}
    if($Product.ContainsKey('Light') -and $Product.Light){Add-Box $Nodes 'led_bar' 'Illuminazione LED' 0 ($h-0.015) ($d/2-0.03) ($w*0.65) 0.01 0.015 'light'}
}

function New-ProductDae {
    param([hashtable]$Product,[hashtable]$Variant,[string]$Path)
    $nodes=[System.Collections.Generic.List[string]]::new();New-BoxCabinet $nodes $Product $Variant
    $roles=@('body','frame','glass','shelf_glass');if($Product.Light){$roles+='light'}
    $roleKey=@{body=$Variant.Body;frame=$Variant.Frame;glass='vetro';shelf_glass='vetro';light='bianco'}
    $images=[System.Collections.Generic.List[string]]::new();$effects=[System.Collections.Generic.List[string]]::new();$materials=[System.Collections.Generic.List[string]]::new()
    foreach($role in $roles){$finishKey=$roleKey[$role];$finish=$finishes[$finishKey];$images.Add("    <image id=`"img_$role`" name=`"$($finish.Name)`"><init_from>textures/$finishKey.png</init_from></image>");$isGlass=$role -in @('glass','shelf_glass');$diffuse=if($isGlass){'<color>0.72 0.82 0.84 1</color>'}else{"<texture texture=`"sampler_$role`" texcoord=`"CHANNEL0`"/>"};$sampler=if($isGlass){''}else{"<newparam sid=`"surface_$role`"><surface type=`"2D`"><init_from>img_$role</init_from></surface></newparam><newparam sid=`"sampler_$role`"><sampler2D><source>surface_$role</source><wrap_s>WRAP</wrap_s><wrap_t>WRAP</wrap_t><minfilter>LINEAR_MIPMAP_LINEAR</minfilter><magfilter>LINEAR</magfilter></sampler2D></newparam>"};$trans=if($role -eq 'glass'){'<transparent opaque="A_ONE"><color>1 1 1 0.2</color></transparent><transparency><float>0.2</float></transparency>'}elseif($role -eq 'shelf_glass'){'<transparent opaque="A_ONE"><color>1 1 1 0.4</color></transparent><transparency><float>0.4</float></transparency>'}else{''};$effects.Add("    <effect id=`"fx_$role`"><profile_COMMON>$sampler<technique sid=`"common`"><phong><ambient><color>0.18 0.18 0.18 1</color></ambient><diffuse>$diffuse</diffuse><specular><color>0.3 0.3 0.3 1</color></specular><shininess><float>$(if($isGlass){'65'}else{'6'})</float></shininess>$trans</phong></technique></profile_COMMON></effect>");$materials.Add("    <material id=`"mat_$role`" name=`"$($finish.Name) $role`"><instance_effect url=`"#fx_$role`"/></material>")}
    $faceP='4 0 5 1 6 2 7 3 1 0 0 1 3 2 2 3 5 0 1 1 2 2 6 3 0 0 4 1 7 2 3 3 3 0 7 1 6 2 2 3 0 0 1 1 5 2 4 3'
    $name="$($Product.Name) art. $($Variant.Sku)"
    $xml=@"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>display_cabinets IKEA recursive model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_images>
$($images -join "`n")
  </library_images>
  <library_effects>
$($effects -join "`n")
  </library_effects>
  <library_materials>
$($materials -join "`n")
  </library_materials>
  <library_geometries><geometry id="box_geometry" name="panel"><mesh><source id="box_positions"><float_array id="box_positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#box_positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source><source id="box_uv"><float_array id="box_uv_array" count="8">0 0 1 0 1 1 0 1</float_array><technique_common><accessor source="#box_uv_array" count="4" stride="2"><param name="S" type="float"/><param name="T" type="float"/></accessor></technique_common></source><vertices id="box_vertices"><input semantic="POSITION" source="#box_positions"/></vertices><polylist count="6" material="surface_material"><input semantic="VERTEX" source="#box_vertices" offset="0"/><input semantic="TEXCOORD" source="#box_uv" offset="1" set="0"/><vcount>4 4 4 4 4 4</vcount><p>$faceP</p></polylist></mesh></geometry></library_geometries>
  <library_visual_scenes><visual_scene id="VITRINE_scene" name="$name">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#VITRINE_scene"/></scene>
</COLLADA>
"@
    [System.IO.File]::WriteAllText($Path,$xml,[System.Text.UTF8Encoding]::new($false))
}





$outputDirectoryPath=$OutputDirectory
New-Item -ItemType Directory -Force -Path $outputDirectoryPath | Out-Null
$textureDirectory=Join-Path $outputDirectoryPath 'textures'
New-Item -ItemType Directory -Force -Path $textureDirectory | Out-Null
foreach($key in $finishes.Keys){New-Texture -Path (Join-Path $textureDirectory "$key.png") -Finish $finishes[$key]}
$outputs=[System.Collections.Generic.List[string]]::new()
foreach($product in $catalog){
    $folderName=$product.Id -replace '-\d.*$',''
    $productDirectory=Join-Path $outputDirectoryPath $folderName
    New-Item -ItemType Directory -Force -Path $productDirectory | Out-Null
    foreach($variant in $product.Variants){
        $file="VETRINA_$($product.Id)_$($variant.Sku).dae"
        $relativeFile=Join-Path $folderName $file
        if($outputs -contains $relativeFile){continue}
        $outputs.Add($relativeFile)
        New-VitrineModel -Product $product -Variant $variant -OutputPath (Join-Path $productDirectory $file)
    }
}
Write-Output "Generated $($outputs.Count) display cabinet models in $outputDirectoryPath"