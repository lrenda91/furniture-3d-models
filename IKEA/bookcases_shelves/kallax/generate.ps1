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
$edgeFinish = $config.edgeFinish

function New-FinishTexture {
    param([string]$Path, [hashtable]$Finish)

    $size = 512
    $bitmap = [System.Drawing.Bitmap]::new($size, $size)
    $base = $Finish.Base
    try {
        for ($y = 0; $y -lt $size; $y++) {
            for ($x = 0; $x -lt $size; $x++) {
                $grain = 0.0
                if ($Finish.Wood) {
                    $wave = [Math]::Sin(($x * 0.075) + ([Math]::Sin($y * 0.018) * 2.4))
                    $grain = ($wave * 7.5) + ([Math]::Sin($x * 0.31 + $y * 0.012) * 2.1)
                } elseif ($Finish.Gloss) {
                    $grain = 1.0 * [Math]::Sin(($x + $y) * 0.012)
                }
                $noise = ((($x * 17 + $y * 31) % 13) - 6) * 0.22
                $red = [Math]::Max(0, [Math]::Min(255, [int]($base[0] + $grain + $noise)))
                $green = [Math]::Max(0, [Math]::Min(255, [int]($base[1] + $grain + $noise)))
                $blue = [Math]::Max(0, [Math]::Min(255, [int]($base[2] + $grain + $noise)))
                $bitmap.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($red, $green, $blue))
            }
        }
        $bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $bitmap.Dispose()
    }
}

function Format-Number([double]$Value) {
    return $Value.ToString('0.######', [Globalization.CultureInfo]::InvariantCulture)
}

function New-BoardNode {
    param([string]$Id, [string]$Name, [double]$X, [double]$Y, [double]$Z, [double]$Width, [double]$Height, [double]$Depth)
    return "      <node id=`"$Id`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate><scale>$(Format-Number $Width) $(Format-Number $Height) $(Format-Number $Depth)</scale><instance_geometry url=`"#board_geometry`"><bind_material><technique_common><instance_material symbol=`"board_material`" target=`"#board_material`"/><instance_material symbol=`"edge_material`" target=`"#edge_material`"/></technique_common></bind_material></instance_geometry></node>"
}

function New-ColladaModel {
    param([string]$Path, [hashtable]$Product, [string]$FinishKey, [hashtable]$Finish)

    $width = $Product.W / 100.0
    $height = $Product.H / 100.0
    $depth = 0.39
    $thickness = 0.038
    $columns = $Product.C
    $rows = $Product.R
    $cellWidth = ($width - (($columns + 1) * $thickness)) / $columns
    $cellHeight = ($height - (($rows + 1) * $thickness)) / $rows
    $nodes = [System.Collections.Generic.List[string]]::new()

    $nodes.Add((New-BoardNode 'side_left' 'Fianco sinistro' (-$width / 2 + $thickness / 2) 0 0 $thickness $height $depth))
    $nodes.Add((New-BoardNode 'side_right' 'Fianco destro' ($width / 2 - $thickness / 2) 0 0 $thickness $height $depth))
    $nodes.Add((New-BoardNode 'top' 'Pannello superiore' 0 ($height / 2 - $thickness / 2) 0 ($width - 2 * $thickness) $thickness $depth))
    $nodes.Add((New-BoardNode 'bottom' 'Pannello inferiore' 0 (-$height / 2 + $thickness / 2) 0 ($width - 2 * $thickness) $thickness $depth))

    for ($column = 1; $column -lt $columns; $column++) {
        $x = -$width / 2 + $thickness + ($column * $cellWidth) + (($column - 1) * $thickness) + ($thickness / 2)
        $nodes.Add((New-BoardNode "divider_v_$column" "Divisorio verticale $column" $x 0 0 $thickness ($height - 2 * $thickness) $depth))
    }

    for ($row = 1; $row -lt $rows; $row++) {
        $y = -$height / 2 + $thickness + ($row * $cellHeight) + (($row - 1) * $thickness) + ($thickness / 2)
        for ($column = 0; $column -lt $columns; $column++) {
            $x = -$width / 2 + $thickness + ($column * ($cellWidth + $thickness)) + ($cellWidth / 2)
            $nodes.Add((New-BoardNode "shelf_${column}_$row" "Ripiano $row colonna $column" $x $y 0 $cellWidth $thickness $depth))
        }
    }

    $faceVertices = @(4,5,6,7, 1,0,3,2, 5,1,2,6, 0,4,7,3, 3,7,6,2, 0,1,5,4)
    $bodyPairs = [System.Collections.Generic.List[string]]::new()
    for ($face = 1; $face -lt 6; $face++) {
        for ($corner = 0; $corner -lt 4; $corner++) {
            $bodyPairs.Add("$($faceVertices[$face * 4 + $corner]) $corner")
        }
    }
    $edgePairs = [System.Collections.Generic.List[string]]::new()
    for ($corner = 0; $corner -lt 4; $corner++) {
        $edgePairs.Add("$($faceVertices[$corner]) $corner")
    }
    $bodyP = $bodyPairs -join ' '
    $edgeP = $edgePairs -join ' '
    $boardTexturePath = "textures/$FinishKey.png"
    $edgeTexturePath = if ($Finish.TwoTone) { 'textures/rovere-bordo.png' } else { $boardTexturePath }
    $edgeMaterialName = if ($Finish.TwoTone) { $edgeFinish.Name } else { $Finish.Name }
    $shininess = if ($Finish.Gloss) { '38' } else { '4' }
    $specular = if ($Finish.Gloss) { '0.55 0.55 0.55 1' } else { '0.08 0.08 0.08 1' }
    $modelName = "KALLAX $($Product.W)x$($Product.H) $($Finish.Name)"
    $nodeXml = $nodes -join "`n"

    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>KALLAX parametric model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
    <library_images><image id="board_image" name="$($Finish.Name)"><init_from>$boardTexturePath</init_from></image><image id="edge_image" name="$edgeMaterialName"><init_from>$edgeTexturePath</init_from></image></library_images>
    <library_effects>
        <effect id="board_effect"><profile_COMMON><newparam sid="board_surface"><surface type="2D"><init_from>board_image</init_from></surface></newparam><newparam sid="board_sampler"><sampler2D><source>board_surface</source><wrap_s>WRAP</wrap_s><wrap_t>WRAP</wrap_t><minfilter>LINEAR_MIPMAP_LINEAR</minfilter><magfilter>LINEAR</magfilter></sampler2D></newparam><technique sid="common"><phong><emission><color>0 0 0 1</color></emission><ambient><color>0.15 0.15 0.15 1</color></ambient><diffuse><texture texture="board_sampler" texcoord="CHANNEL0"/></diffuse><specular><color>$specular</color></specular><shininess><float>$shininess</float></shininess></phong></technique></profile_COMMON></effect>
        <effect id="edge_effect"><profile_COMMON><newparam sid="edge_surface"><surface type="2D"><init_from>edge_image</init_from></surface></newparam><newparam sid="edge_sampler"><sampler2D><source>edge_surface</source><wrap_s>WRAP</wrap_s><wrap_t>WRAP</wrap_t><minfilter>LINEAR_MIPMAP_LINEAR</minfilter><magfilter>LINEAR</magfilter></sampler2D></newparam><technique sid="common"><lambert><diffuse><texture texture="edge_sampler" texcoord="CHANNEL0"/></diffuse></lambert></technique></profile_COMMON></effect>
    </library_effects>
    <library_materials><material id="board_material" name="$($Finish.Name)"><instance_effect url="#board_effect"/></material><material id="edge_material" name="$edgeMaterialName"><instance_effect url="#edge_effect"/></material></library_materials>
  <library_geometries><geometry id="board_geometry" name="panel"><mesh>
    <source id="board_positions"><float_array id="board_positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#board_positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>
        <source id="board_uv"><float_array id="board_uv_array" count="8">0 0 1 0 1 1 0 1</float_array><technique_common><accessor source="#board_uv_array" count="4" stride="2"><param name="S" type="float"/><param name="T" type="float"/></accessor></technique_common></source>
    <vertices id="board_vertices"><input semantic="POSITION" source="#board_positions"/></vertices>
        <polylist count="5" material="board_material"><input semantic="VERTEX" source="#board_vertices" offset="0"/><input semantic="TEXCOORD" source="#board_uv" offset="1" set="0"/><vcount>4 4 4 4 4</vcount><p>$bodyP</p></polylist>
        <polylist count="1" material="edge_material"><input semantic="VERTEX" source="#board_vertices" offset="0"/><input semantic="TEXCOORD" source="#board_uv" offset="1" set="0"/><vcount>4</vcount><p>$edgeP</p></polylist>
  </mesh></geometry></library_geometries>
  <library_visual_scenes><visual_scene id="KALLAX_scene" name="$modelName">
$nodeXml
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#KALLAX_scene"/></scene>
</COLLADA>
"@
    [System.IO.File]::WriteAllText($Path, $xml, [System.Text.UTF8Encoding]::new($false))
}

$textureDirectory = Join-Path $OutputDirectory 'textures'
New-Item -ItemType Directory -Force -Path $textureDirectory | Out-Null
foreach ($key in $finishes.Keys) {
    New-FinishTexture -Path (Join-Path $textureDirectory "$key.png") -Finish $finishes[$key]
}
New-FinishTexture -Path (Join-Path $textureDirectory 'rovere-bordo.png') -Finish $edgeFinish

$modelCount = 0
foreach ($product in $catalog) {
    foreach ($finishKey in $product.F) {
        $finish = $finishes[$finishKey]
        $fileName = "KALLAX_$($product.W)x$($product.H)_$finishKey.dae"
        New-ColladaModel -Path (Join-Path $OutputDirectory $fileName) -Product $product -FinishKey $finishKey -Finish $finish
        $modelCount++
    }
}

Write-Output "Generated $modelCount COLLADA models in $OutputDirectory"