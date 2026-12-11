$ErrorActionPreference = 'Stop'

$generators = @(Get-ChildItem -LiteralPath $PSScriptRoot -Recurse -File -Filter 'generate.ps1' |
    Sort-Object FullName)

if ($generators.Count -eq 0) {
    throw "No provider generators named 'generate.ps1' were found under $PSScriptRoot."
}

foreach ($generator in $generators) {
    $relativePath = $generator.FullName.Substring($PSScriptRoot.Length + 1)
    Write-Output "Running $relativePath"
    & $generator.FullName
    if (-not $?) {
        throw "Generator failed: $relativePath"
    }
}