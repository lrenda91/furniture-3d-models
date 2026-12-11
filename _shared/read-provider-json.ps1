function ConvertTo-ProviderValue {
    param([object]$Value)

    if ($null -eq $Value) {
        return $null
    }
    if ($Value -is [System.Management.Automation.PSCustomObject]) {
        $result = @{}
        foreach ($property in $Value.PSObject.Properties) {
            $result[$property.Name] = ConvertTo-ProviderValue $property.Value
        }
        return $result
    }
    if ($Value -is [System.Collections.IDictionary]) {
        $result = @{}
        foreach ($key in $Value.Keys) {
            $result[$key] = ConvertTo-ProviderValue $Value[$key]
        }
        return $result
    }
    if ($Value -is [System.Array]) {
        $result = @()
        foreach ($item in $Value) {
            $result += ,(ConvertTo-ProviderValue $item)
        }
        return ,$result
    }
    return $Value
}

function Read-ProviderJson {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Provider configuration not found: $Path"
    }
    $json = [System.IO.File]::ReadAllText($Path)
    $parsed = ConvertFrom-Json -InputObject $json
    return ConvertTo-ProviderValue $parsed
}