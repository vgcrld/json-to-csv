param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$InputFile,

    [Parameter(Position = 1)]
    [string]$OutputFile
)

<#
.SYNOPSIS
    Converts a JSON file containing an array of objects into a flat CSV.

.DESCRIPTION
    Reads a JSON array of hashtables/objects and writes a CSV where each object
    becomes a row and each property becomes a column. Nested objects and arrays
    are flattened using dotted property names (e.g. address.city).

.EXAMPLE
    pwsh ./JsonToFlatCsv.ps1 -InputFile data.json
    pwsh ./JsonToFlatCsv.ps1 -InputFile data.json -OutputFile results.csv
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Flatten-Object {
    param(
        [Parameter(ValueFromPipeline = $true)]
        $InputObject,
        [string]$Prefix = ''
    )

    process {
        if ($null -eq $InputObject) { return }

        $result = [ordered]@{}

        # Handle PSCustomObject / hashtables
        $props = if ($InputObject -is [System.Collections.IDictionary]) {
            $InputObject.Keys
        } else {
            $InputObject.PSObject.Properties.Name
        }

        foreach ($prop in $props) {
            # Assign inside each branch: "$value = if (...)" would unroll single-item arrays
            if ($InputObject -is [System.Collections.IDictionary]) {
                $value = $InputObject[$prop]
            } else {
                $value = $InputObject.$prop
            }

            $key = if ($Prefix) { "$Prefix.$prop" } else { $prop }

            if ($null -eq $value) {
                $result[$key] = $null
            }
            elseif ($value -is [System.Collections.IDictionary] -or 
                    ($value -is [PSCustomObject] -and @($value.PSObject.Properties).Count -gt 0 -and 
                     $value -isnot [string] -and $value -isnot [datetime] -and $value -isnot [decimal])) {
                # Recurse into nested objects
                $nested = Flatten-Object -InputObject $value -Prefix $key
                foreach ($n in $nested.GetEnumerator()) {
                    $result[$n.Key] = $n.Value
                }
            }
            elseif ($value -is [System.Collections.IEnumerable] -and $value -isnot [string]) {
                # Arrays / collections → join as comma-separated string (or index if complex)
                $items = @($value)
                if ($items.Count -eq 0) {
                    $result[$key] = $null
                }
                elseif ($items[0] -is [string] -or $items[0] -is [int] -or $items[0] -is [double] -or $items[0] -is [bool]) {
                    $result[$key] = ($items | ForEach-Object { "$_" }) -join ', '
                }
                else {
                    # Complex array items: flatten each with index
                    for ($i = 0; $i -lt $items.Count; $i++) {
                        $indexedKey = "$key[$i]"
                        $nested = Flatten-Object -InputObject $items[$i] -Prefix $indexedKey
                        foreach ($n in $nested.GetEnumerator()) {
                            $result[$n.Key] = $n.Value
                        }
                    }
                }
            }
            else {
                $result[$key] = $value
            }
        }

        return $result
    }
}

# Resolve paths
$InputFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InputFile)

if (-not (Test-Path -LiteralPath $InputFile)) {
    throw "Input file not found: $InputFile"
}

if (-not $OutputFile) {
    $OutputFile = [System.IO.Path]::ChangeExtension($InputFile, '.csv')
} else {
    $OutputFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputFile)
}

Write-Host "Reading JSON from: $InputFile"

$raw = Get-Content -LiteralPath $InputFile -Raw -Encoding UTF8
$json = $raw | ConvertFrom-Json

# Ensure we have an array
if ($json -isnot [System.Collections.IEnumerable] -or $json -is [string]) {
    $json = @($json)
}

if ($json.Count -eq 0) {
    Write-Warning "JSON array is empty. Creating empty CSV."
    '' | Set-Content -LiteralPath $OutputFile -Encoding UTF8
    return
}

Write-Host "Flattening $($json.Count) object(s)..."

$flatRows = foreach ($item in $json) {
    Flatten-Object -InputObject $item
}

# Collect all unique column names (preserve order of first occurrence)
$columns = [System.Collections.Generic.List[string]]::new()
$seen = @{}

foreach ($row in $flatRows) {
    foreach ($key in $row.Keys) {
        if (-not $seen.ContainsKey($key)) {
            $seen[$key] = $true
            $columns.Add($key)
        }
    }
}

Write-Host "Writing CSV with $($columns.Count) column(s) to: $OutputFile"

# Build CSV manually so we control column order and quoting
$sb = [System.Text.StringBuilder]::new()

# Header
$header = ($columns | ForEach-Object { '"' + ($_ -replace '"', '""') + '"' }) -join ','
[void]$sb.AppendLine($header)

foreach ($row in $flatRows) {
    $values = foreach ($col in $columns) {
        $val = $row[$col]
        if ($null -eq $val) {
            '""'
        }
        else {
            $s = "$val" -replace '"', '""'
            "`"$s`""
        }
    }
    [void]$sb.AppendLine(($values -join ','))
}

[System.IO.File]::WriteAllText($OutputFile, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))

Write-Host "Done. $($flatRows.Count) row(s) written."
