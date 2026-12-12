param(
    [string]$OutputDirectory = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$repositoryRoot = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
. (Join-Path $repositoryRoot '_shared/read-provider-json.ps1')
$model = Read-ProviderJson (Join-Path $PSScriptRoot 'model.json')

if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    throw "Output directory does not exist: $OutputDirectory"
}

function Format-Number([double]$Value) {
    return $Value.ToString('0.######', [Globalization.CultureInfo]::InvariantCulture)
}

function New-OakTexture {
    param([string]$Path, [hashtable]$Parameters)

    $size = [int]$Parameters.size
    $base = $Parameters.baseRgb
    $bitmap = [System.Drawing.Bitmap]::new($size, $size)
    try {
        for ($y = 0; $y -lt $size; $y++) {
            for ($x = 0; $x -lt $size; $x++) {
                $grain = 8 * [Math]::Sin($x * 0.16 + 1.4 * [Math]::Sin($y * 0.025)) + 3 * [Math]::Sin($x * 0.43)
                $noise = ((($x * 11 + $y * 17) % 17) - 8) * 0.3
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

function Add-Box {
    param(
        [System.Collections.Generic.List[string]]$Nodes,
        [string]$Name,
        [double]$X, [double]$Y, [double]$Z,
        [double]$Width, [double]$Height, [double]$Depth,
        [string]$Material,
        [double]$AxisX = 0, [double]$AxisZ = 0, [double]$Angle = 0
    )

    $index = $Nodes.Count
    $rotation = if ($Angle -ne 0) { "<rotate>$(Format-Number $AxisX) 0 $(Format-Number $AxisZ) $(Format-Number $Angle)</rotate>" } else { '' }
    $Nodes.Add("      <node id=`"part_$index`" name=`"$Name`"><translate>$(Format-Number $X) $(Format-Number $Y) $(Format-Number $Z)</translate>$rotation<scale>$(Format-Number $Width) $(Format-Number $Height) $(Format-Number $Depth)</scale><instance_geometry url=`"#box_geometry`"><bind_material><technique_common><instance_material symbol=`"surface_material`" target=`"#mat_$Material`"><bind_vertex_input semantic=`"CHANNEL0`" input_semantic=`"TEXCOORD`" input_set=`"0`"/></instance_material></technique_common></bind_material></instance_geometry></node>")
}

function Add-Leg {
    param(
        [System.Collections.Generic.List[string]]$Nodes,
        [double]$LowerX, [double]$LowerY, [double]$LowerZ,
        [double]$UpperX, [double]$UpperY, [double]$UpperZ,
        [double]$Section
    )

    $deltaX = $UpperX - $LowerX
    $deltaY = $UpperY - $LowerY
    $deltaZ = $UpperZ - $LowerZ
    $length = [Math]::Sqrt($deltaX * $deltaX + $deltaY * $deltaY + $deltaZ * $deltaZ)
    $horizontal = [Math]::Sqrt($deltaX * $deltaX + $deltaZ * $deltaZ)
    $angle = [Math]::Acos($deltaY / $length) * 180 / [Math]::PI
    Add-Box $Nodes 'Crossed metal leg' (($LowerX + $UpperX) / 2) (($LowerY + $UpperY) / 2) (($LowerZ + $UpperZ) / 2) $Section $length $Section 'metal' ($deltaZ / $horizontal) (-$deltaX / $horizontal) $angle
}

function New-BarkerModel {
    param([hashtable]$Variant, [string]$Path, [hashtable]$Oak, [hashtable]$Metal)

    if ($Variant.geometry.recipe -ne 'deghi.barker.table.v1') {
        throw "Unsupported Barker geometry recipe: $($Variant.geometry.recipe)"
    }
    $options = $Variant.geometry.customization
    $width = [double]$Variant.dimensions.width / 1000
    $height = [double]$Variant.dimensions.height / 1000
    $depth = [double]$Variant.dimensions.depth / 1000
    $leafWidth = [double]$options.leafWidthMm / 1000
    $edgeHeight = [double]$options.edgeHeightMm / 1000
    $leafThickness = [double]$options.leafThicknessMm / 1000
    $leafCount = [int]$options.extensionLeaves
    $baseWidth = [double]$options.baseWidthMm / 1000
    $baseDepth = [double]$options.baseDepthMm / 1000
    $section = [double]$options.legSectionMm / 1000
    $endWidth = ($width - $leafCount * $leafWidth) / 2
    if ($leafCount -lt 0 -or $leafCount -gt 2 -or $endWidth -le 0) {
        throw "Invalid Barker configuration: $($Variant.id)"
    }

    $nodes = [System.Collections.Generic.List[string]]::new()
    foreach ($side in @(-1, 1)) {
        Add-Box $nodes 'Tabletop end' ($side * ($width / 2 - $endWidth / 2)) ($height - $edgeHeight / 2) 0 $endWidth $edgeHeight $depth 'oak'
    }
    for ($leaf = 0; $leaf -lt $leafCount; $leaf++) {
        $leafX = -($leafCount * $leafWidth) / 2 + ($leaf + 0.5) * $leafWidth
        Add-Box $nodes "Extension leaf $($leaf + 1)" $leafX ($height - $leafThickness / 2) 0 $leafWidth $leafThickness $depth 'oak'
    }
    foreach ($xSide in @(-1, 1)) {
        foreach ($zSide in @(-1, 1)) {
            Add-Leg $nodes ($xSide * ($baseWidth / 2 - $section / 2)) ($section / 2) ($zSide * ($baseDepth / 2 - $section / 2)) (-$xSide * $baseWidth * 0.12) ($height - $edgeHeight) (-$zSide * $baseDepth * 0.12) $section
        }
    }

    $metalColor = ($Metal.color | ForEach-Object { Format-Number ([double]$_) }) -join ' '
    $name = [System.Security.SecurityElement]::Escape($Variant.name)
    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset><contributor><authoring_tool>Barker model generator</authoring_tool></contributor><unit name="meter" meter="1"/><up_axis>Y_UP</up_axis></asset>
  <library_images><image id="oak_image"><init_from>textures/barker-oak.png</init_from></image></library_images>
  <library_effects>
    <effect id="oak_effect"><profile_COMMON><newparam sid="oak_surface"><surface type="2D"><init_from>oak_image</init_from></surface></newparam><newparam sid="oak_sampler"><sampler2D><source>oak_surface</source></sampler2D></newparam><technique sid="common"><lambert><diffuse><texture texture="oak_sampler" texcoord="CHANNEL0"/></diffuse></lambert></technique></profile_COMMON></effect>
    <effect id="metal_effect"><profile_COMMON><technique sid="common"><phong><diffuse><color>$metalColor</color></diffuse><specular><color>0.15 0.15 0.15 1</color></specular><shininess><float>16</float></shininess></phong></technique></profile_COMMON></effect>
  </library_effects>
  <library_materials><material id="mat_oak" name="rustic oak"><instance_effect url="#oak_effect"/></material><material id="mat_metal" name="black metal"><instance_effect url="#metal_effect"/></material></library_materials>
  <library_geometries><geometry id="box_geometry" name="Furniture part"><mesh>
    <source id="positions"><float_array id="positions_array" count="24">-0.5 -0.5 -0.5 0.5 -0.5 -0.5 0.5 0.5 -0.5 -0.5 0.5 -0.5 -0.5 -0.5 0.5 0.5 -0.5 0.5 0.5 0.5 0.5 -0.5 0.5 0.5</float_array><technique_common><accessor source="#positions_array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>
    <source id="uv"><float_array id="uv_array" count="8">0 0 1 0 1 1 0 1</float_array><technique_common><accessor source="#uv_array" count="4" stride="2"><param name="S" type="float"/><param name="T" type="float"/></accessor></technique_common></source>
    <vertices id="vertices"><input semantic="POSITION" source="#positions"/></vertices>
    <polylist count="6" material="surface_material"><input semantic="VERTEX" source="#vertices" offset="0"/><input semantic="TEXCOORD" source="#uv" offset="1" set="0"/><vcount>4 4 4 4 4 4</vcount><p>4 0 5 1 6 2 7 3 1 0 0 1 3 2 2 3 5 0 1 1 2 2 6 3 0 0 4 1 7 2 3 3 3 0 7 1 6 2 2 3 0 0 1 1 5 2 4 3</p></polylist>
  </mesh></geometry></library_geometries>
  <library_visual_scenes><visual_scene id="barker_scene" name="$name">
$($nodes -join "`n")
  </visual_scene></library_visual_scenes>
  <scene><instance_visual_scene url="#barker_scene"/></scene>
</COLLADA>
"@
    [System.IO.File]::WriteAllText($Path, $xml, [System.Text.UTF8Encoding]::new($false))
}

$oak = @($model.materials | Where-Object { $_.id -eq 'rustic-oak' })[0]
$metal = @($model.materials | Where-Object { $_.id -eq 'black-metal' })[0]
$textureDirectory = Join-Path $OutputDirectory 'textures'
New-Item -ItemType Directory -Force -Path $textureDirectory | Out-Null
New-OakTexture (Join-Path $textureDirectory 'barker-oak.png') $oak.texture.parameters
foreach ($variant in $model.variants) {
    New-BarkerModel $variant (Join-Path $OutputDirectory "BARKER_$($variant.id).dae") $oak $metal
}
Write-Output "Generated $($model.variants.Count) Barker models in $OutputDirectory"