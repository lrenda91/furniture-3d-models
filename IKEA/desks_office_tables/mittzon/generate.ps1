param(
    [string]$OutputDirectory = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$ikeaRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
. (Join-Path $ikeaRoot '../_shared/read-provider-json.ps1')
$config = Read-ProviderJson (Join-Path $PSScriptRoot 'model.json')
$finishes = $config.finishes
$deskLooks = $config.deskLooks
$conferenceLooks = $config.conferenceLooks
$desks = $config.desks
$meetingTables = $config.meetingTables
$mobileFrames = $config.mobileFrames
$specialModels = $config.specialModels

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
            $grain = 0.0
            switch ($Finish.Pattern) {
                'wood' { $grain = 9*[Math]::Sin($x*0.095 + [Math]::Sin($y*0.022)*2) + 2.5*[Math]::Sin($x*0.31) }
                'metal' { $grain = 3*[Math]::Sin($x*0.38) }
                'fabric' { $grain = ((($x + $y) % 5) - 2) * 2.0 + 1.5*[Math]::Sin($x*0.08 + $y*0.08) }
            }
            $noise = ((($x*7 + $y*13) % 11) - 5) * 0.3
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

function New-RoundGeometry {
    $segments=24
    $positions=[System.Collections.Generic.List[string]]::new()
    for($ring=0;$ring -lt 2;$ring++){
        $y=if($ring -eq 0){0.5}else{-0.5}
        for($i=0;$i -lt $segments;$i++){
            $angle=2*[Math]::PI*$i/$segments
            $positions.Add("$(Format-Number ([Math]::Cos($angle))) $(Format-Number $y) $(Format-Number ([Math]::Sin($angle)))")
        }
    }
    $positions.Add('0 0.5 0')
    $positions.Add('0 -0.5 0')
    $uv=[System.Collections.Generic.List[string]]::new()
    for($i=0;$i -lt $segments;$i++){
        $angle=2*[Math]::PI*$i/$segments
        $uv.Add("$(Format-Number (0.5+0.5*[Math]::Cos($angle))) $(Format-Number (0.5+0.5*[Math]::Sin($angle)))")
    }
    for($i=0;$i -lt $segments;$i++){
        $angle=2*[Math]::PI*$i/$segments
        $uv.Add("$(Format-Number (0.5+0.5*[Math]::Cos($angle))) $(Format-Number (0.5+0.5*[Math]::Sin($angle)))")
    }
    $uv.Add('0.5 0.5');$uv.Add('0.5 0.5');$uv.Add('0 0');$uv.Add('1 0');$uv.Add('1 1');$uv.Add('0 1')
    $topPairs=[System.Collections.Generic.List[string]]::new();$bottomPairs=[System.Collections.Generic.List[string]]::new();$sidePairs=[System.Collections.Generic.List[string]]::new()
    for($i=0;$i -lt $segments;$i++){
        $next=($i+1)%$segments
        $topPairs.Add("$i $i")
        $bottomIndex=$segments+($segments-1-$i)
        $bottomPairs.Add("$bottomIndex $bottomIndex")
        $sideUvStart=2*$segments+2
        $sidePairs.Add("$i $sideUvStart");$sidePairs.Add("$($segments+$i) $($sideUvStart+1)");$sidePairs.Add("$($segments+$next) $($sideUvStart+2)");$sidePairs.Add("$next $($sideUvStart+3)")
    }
    $quadCounts=('4 ' * $segments).Trim()
    $topCount=('3 ' * $segments).Trim();$bottomCount=$topCount
    return @"
    <geometry id="round_geometry" name="worktop rotondo"><mesh>
      <source id="round_positions"><float_array id="round_positions_array" count="$($positions.Count*3)">$($positions -join ' ')</float_array><technique_common><accessor source="#round_positions_array" count="$($positions.Count)" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>
      <source id="round_uv"><float_array id="round_uv_array" count="$($uv.Count*2)">$($uv -join ' ')</float_array><technique_common><accessor source="#round_uv_array" count="$($uv.Count)" stride="2"><param name="S" type="float"/><param name="T" type="float"/></accessor></technique_common></source>
      <vertices id="round_vertices"><input semantic="POSITION" source="#round_positions"/></vertices>
      <polylist count="1" material="surface_material"><input semantic="VERTEX" source="#round_vertices" offset="0"/><input semantic="TEXCOORD" source="#round_uv" offset="1" set="0"/><vcount>$segments</vcount><p>$($topPairs -join ' ')</p></polylist>
      <polylist count="1" material="surface_material"><input semantic="VERTEX" source="#round_vertices" offset="0"/><input semantic="TEXCOORD" source="#round_uv" offset="1" set="0"/><vcount>$segments</vcount><p>$($bottomPairs -join ' ')</p></polylist>
      <polylist count="$segments" material="surface_material"><input semantic="VERTEX" source="#round_vertices" offset="0"/><input semantic="TEXCOORD" source="#round_uv" offset="1" set="0"/><vcount>$quadCounts</vcount><p>$($sidePairs -join ' ')</p></polylist>
    </mesh></geometry>
"@
}

function New-Model {
    param([string]$Path,[hashtable]$Product,[hashtable]$Look)
    $w=$Product.W/100.0;$d=$Product.D/100.0;$h=$Product.H/100.0
    $topThickness=0.028;$nodes=[System.Collections.Generic.List[string]]::new()
    $topY=$h-$topThickness/2
    if($Product.Kind -eq 'screen'){
        $panelY=if($d -ge 0.07){$h/2+0.02}else{$h/2}
        Add-Box $nodes 'panel' 'Schermo acustico' 0 $panelY 0 $w ($h-0.04) $d 'fabric'
        if($d -ge 0.07){foreach($sign in @(-1,1)){Add-Box $nodes "foot_$sign" 'Piede stabilizzatore' ($sign*($w/2-0.18)) 0.02 0 0.36 0.04 0.1 'frame'}}
        if($Product.Wheels){foreach($sign in @(-1,1)){Add-Box $nodes "foot_$sign" 'Piede con ruota' ($sign*($w/2-0.08)) 0.04 0 0.06 0.08 0.36 'frame'}}
    } elseif($Product.Kind -eq 'mobile-screen'){
        $panelH=$h*0.84
        Add-Box $nodes 'panel' 'panel acustico' 0 ($panelH/2+0.1) 0 $w $panelH 0.045 'fabric'
        foreach($x in @(-1,1)){Add-Box $nodes "post_$x" 'upright' ($x*($w/2-0.025)) ($panelH/2+0.1) 0 0.05 ($panelH+0.2) 0.05 'frame';Add-Box $nodes "base_$x" 'Base con ruote' ($x*($w/2-0.025)) 0 0 0.08 0.08 0.56 'frame';Add-Box $nodes "wheel_$x" 'Ruota' ($x*($w/2-0.025)) 0.04 0.24 0.055 0.08 0.055 'wheel';Add-Box $nodes "wheelb_$x" 'Ruota' ($x*($w/2-0.025)) 0.04 -0.24 0.055 0.08 0.055 'wheel'}
    } elseif($Product.Kind -eq 'rack'){
        $post=0.025
        foreach($x in @(-1,1)){foreach($z in @(-1,1)){$postX=$x*($w/2-$post/2);$postZ=$z*($d/2-$post/2);Add-Box $nodes "post_${x}_$z" 'upright con ruote' $postX ($h/2) $postZ $post $h $post 'frame';Add-Box $nodes "caster_${x}_$z" 'Ruota' $postX 0.035 $postZ 0.025 0.07 0.025 'wheel'}}
        for($level=1;$level -le $Product.Shelves;$level++){Add-Box $nodes "shelf_$level" 'shelf' 0 ($level*$h/($Product.Shelves+1)) 0 ($w-0.05) 0.025 ($d-0.05) 'top'}
        if($Product.Bar){Add-Box $nodes 'hanger_bar' 'Bastone appendiabiti' 0 ($h-0.16) 0 ($w-0.08) 0.025 0.025 'frame'}
        if($Product.Whiteboard){Add-Box $nodes 'board' 'Lavagna' 0 ($h*0.58) ($d/2-0.02) ($w-0.1) ($h*0.35) 0.025 'board'}
        if($Product.Fabric){Add-Box $nodes 'fabric_panel' 'panel tessile' 0 ($h*0.58) 0 ($w-0.06) ($h*0.44) 0.04 'fabric'}
    } elseif($Product.Kind -eq 'laptop'){
        Add-Box $nodes 'top' 'worktop inclinabile' 0 ($h-0.018) 0 $w 0.036 $d 'top'
        Add-Box $nodes 'post' 'upright centrale' 0 ($h/2) 0 0.06 ($h-0.1) 0.06 'frame'
        Add-Box $nodes 'base_x' 'Base a croce' 0 0 0 ($w*0.65) 0.05 0.07 'frame'
        Add-Box $nodes 'base_z' 'Base a croce' 0 0 0 0.07 0.05 ($d*0.8) 'frame'
        Add-Box $nodes 'caster' 'Ruota' 0 0.02 0.05 0.035 0.04 0.035 'wheel'
    } else {
        if($Product.Shape -eq 'round'){
            $nodes.Add("      <node id=`"top_round`" name=`"Piano rotondo`"><translate>0 $(Format-Number $topY) 0</translate><scale>$(Format-Number ($w/2)) $(Format-Number $topThickness) $(Format-Number ($d/2))</scale><instance_geometry url=`"#round_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_top`"/></technique_common></bind_material></instance_geometry></node>")
        } else { Add-Box $nodes 'top' 'worktop tavolo' 0 $topY 0 $w $topThickness $d 'top' }
        if($Product.Kind -eq 'folding'){
            foreach($x in @(-1,1)){
                Add-Box $nodes "leg_$x" 'Gamba pieghevole' ($x*($w/2-0.13)) (($h-$topThickness)/2) 0 0.045 ($h-$topThickness) 0.055 'frame'
                Add-Box $nodes "foot_$x" 'Ruote e traversa' ($x*($w/2-0.13)) 0.045 0 0.11 0.09 ($d*0.9) 'frame'
                Add-Box $nodes "wheel_$x" 'Ruota' ($x*($w/2-0.13)) 0.035 ($d*0.38) 0.06 0.07 0.06 'wheel'
            }
        } elseif($Product.Kind -eq 'electric'){
            foreach($x in @(-1,1)){
                Add-Box $nodes "column_$x" 'Colonna elettrica telescopica' ($x*$w*0.34) (($h-$topThickness)/2) 0 0.075 ($h-$topThickness) 0.075 'frame'
                Add-Box $nodes "foot_$x" 'Piede a T' ($x*$w*0.34) 0.0275 0 0.09 0.055 ($d*0.72) 'frame'
            }
            Add-Box $nodes 'crossbar' 'Traversa motore' 0 ($h-0.09) 0 ($w*0.66) 0.04 0.055 'frame'
        } else {
            foreach($x in @(-1,1)){
                foreach($z in @(-1,1)){Add-Box $nodes "leg_${x}_$z" 'Gamba' ($x*($w/2-0.09)) (($h-$topThickness)/2) ($z*($d/2-0.09)) 0.045 ($h-$topThickness) 0.045 'frame'}
                Add-Box $nodes "rail_$x" 'Traversa laterale' ($x*($w/2-0.09)) ($h*0.36) 0 0.035 0.035 ($d*0.74) 'frame'
            }
            Add-Box $nodes 'crossbar' 'Traversa centrale' 0 ($h*0.36) 0 ($w*0.78) 0.035 0.035 'frame'
        }
        if($Product.CableTray){Add-Box $nodes 'cable_tray' 'Vassoio passacavi' 0 ($h-0.08) (-$d*0.28) ($w*0.66) 0.045 ($d*0.18) 'accent'}
        if($Product.CablePort){Add-Box $nodes 'cable_port' 'Passacavi' 0 ($h-0.005) 0 ($w*0.1) 0.008 0.08 'accent'}
        if($Product.Kind -eq 'manual'){
            Add-Box $nodes 'undertray' 'Vassoio portacavi' 0 ($h-0.09) 0 ($w*0.62) 0.045 0.16 'accent'
        }
    }

    $roleFinishes=@{top=$Look.Top;frame=$Look.Frame;accent='nero';fabric='beige-tessuto';wheel='nero';board='bianco'}
    $roles=@($nodes|%{if($_ -match 'target="\#mat_([^"]+)'){ $Matches[1] }}|Select-Object -Unique)
    $imageXml=[System.Collections.Generic.List[string]]::new();$effectXml=[System.Collections.Generic.List[string]]::new();$materialXml=[System.Collections.Generic.List[string]]::new()
    foreach($role in $roles){$finishKey=$roleFinishes[$role];$finish=$finishes[$finishKey];$imageXml.Add("    <image id=`"img_$role`" name=`"$($finish.Name)`"><init_from>textures/$finishKey.png</init_from></image>");$transparency=if($role -eq 'fabric'){'<shininess><float>1</float></shininess>'}else{'<shininess><float>5</float></shininess>'};$effectXml.Add("    <effect id=`"fx_$role`"><profile_COMMON><newparam sid=`"surface_$role`"><surface type=`"2D`"><init_from>img_$role</init_from></surface></newparam><newparam sid=`"sampler_$role`"><sampler2D><source>surface_$role</source><wrap_s>WRAP</wrap_s><wrap_t>WRAP</wrap_t><minfilter>LINEAR_MIPMAP_LINEAR</minfilter><magfilter>LINEAR</magfilter></sampler2D></newparam><technique sid=`"common`"><phong><ambient><color>0.18 0.18 0.18 1</color></ambient><diffuse><texture texture=`"sampler_$role`" texcoord=`"CHANNEL0`"/></diffuse><specular><color>0.05 0.05 0.05 1</color></specular>$transparency</phong></technique></profile_COMMON></effect>");$materialXml.Add("    <material id=`"mat_$role`" name=`"$($finish.Name)`"><instance_effect url=`"#fx_$role`"/></material>")}
    $name="$($Product.Name) $($Look.Key)"
    $roundGeometry=if($Product.Shape -eq 'round'){New-RoundGeometry}else{''}
    $xml=@"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>MITTZON parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_images>
$($imageXml -join "`n")
  </library_images>
  <library_effects>
$($effectXml -join "`n")
  </library_effects>
  <library_materials>
$($materialXml -join "`n")
  </library_materials>
  <library_geometries>
    <geometry id="box_geometry" name="panel"><mesh><source id="box_positions"><float_array id="box_positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#box_positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source><source id="box_uv"><float_array id="box_uv_array" count="8">0 0 1 0 1 1 0 1</float_array><technique_common><accessor source="#box_uv_array" count="4" stride="2"><param name="S" type="float"/><param name="T" type="float"/></accessor></technique_common></source><vertices id="box_vertices"><input semantic="POSITION" source="#box_positions"/></vertices><polylist count="6" material="surface_material"><input semantic="VERTEX" source="#box_vertices" offset="0"/><input semantic="TEXCOORD" source="#box_uv" offset="1" set="0"/><vcount>4 4 4 4 4 4</vcount><p>4 0 5 1 6 2 7 3 1 0 0 1 3 2 2 3 5 0 1 1 2 2 6 3 0 0 4 1 7 2 3 3 3 0 7 1 6 2 2 3 0 0 1 1 5 2 4 3</p></polylist></mesh></geometry>
$roundGeometry
  </library_geometries>
  <library_visual_scenes><visual_scene id="MITTZON_scene" name="$name">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#MITTZON_scene"/></scene>
</COLLADA>
"@
    [System.IO.File]::WriteAllText($Path,$xml,[System.Text.UTF8Encoding]::new($false))
}

$textureDirectory=Join-Path $OutputDirectory 'textures'
New-Item -ItemType Directory -Force -Path $textureDirectory | Out-Null
foreach($key in $finishes.Keys){New-Texture -Path (Join-Path $textureDirectory "$key.png") -Finish $finishes[$key]}

$deskCount=0
foreach($desk in $desks){
    $lookSet=if($desk.Kind -eq 'electric'){$deskLooks}else{@($deskLooks|Where-Object{$_.Key -ne 'bianco-bianco'})+@($deskLooks|Where-Object{$_.Key -eq 'bianco-bianco'})}
    foreach($look in $lookSet){
        $product=@{Name=$desk.Name;W=$desk.W;D=$desk.D;H=$desk.H;Kind=$desk.Kind;Shape='rect';CableTray=$true;CablePort=$true}
        $file="MITTZON_$($desk.Id)_$($look.Key).dae"
        New-Model -Path (Join-Path $OutputDirectory $file) -Product $product -Look $look;$deskCount++
    }
}

$meetingCount=0
foreach($table in $meetingTables){
    foreach($look in $conferenceLooks){
        $product=@{Name=$table.Name;W=$table.W;D=$table.D;H=$table.H;Kind='meeting';Shape=$table.Shape;CableTray=$true;CablePort=$true}
        $file="MITTZON_$($table.Id)_$($look.Key).dae"
        New-Model -Path (Join-Path $OutputDirectory $file) -Product $product -Look $look;$meetingCount++
    }
}


$specialCount=0
foreach($special in $specialModels){
    foreach($look in $special.Looks){
        $product=@{};foreach($key in $special.Keys){if($key -notin @('Id','Looks')){$product[$key]=$special[$key]}}
        $file="MITTZON_$($special.Id)_$($look.Key).dae"
        New-Model -Path (Join-Path $OutputDirectory $file) -Product $product -Look $look;$specialCount++
    }
}

$mobileCount=0
$mobileIndex=0
foreach($layout in $mobileFrames){
    $mobileIndex++
    $product=@{Name=$layout.Name;W=85;D=50;H=205;Kind='rack';Shape='rect';CableTray=$false;CablePort=$false;Shelves=$layout.Shelves;Bar=$layout.Bar;Fabric=$layout.Fabric;Whiteboard=$layout.Whiteboard}
    $look=@{Key='bianco-gunnared-beige';Top='bianco';Frame='bianco'}
    $file="MITTZON_carrello-layout-$mobileIndex.dae"
    New-Model -Path (Join-Path $OutputDirectory $file) -Product $product -Look $look
    $mobileCount++
}

Write-Output "Generated $($deskCount+$meetingCount+$specialCount+$mobileCount) MITTZON models ($deskCount desks, $meetingCount conference tables, $($specialCount+$mobileCount) mobile and acoustic units) in $OutputDirectory"