param(
    [string]$OutputDirectory = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'

$ikeaRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$sharedGenerator = Join-Path $ikeaRoot '../_shared/generate-family-model.ps1'
& $sharedGenerator -OutputDirectory $OutputDirectory -ModelDataPath (Join-Path $PSScriptRoot 'model.json')
if (-not $?) {
    throw "Family model generation failed in $PSScriptRoot"
}