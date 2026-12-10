# JsonToFlatCsv

`JsonToFlatCsv.ps1` converts a JSON file containing an array of objects into a flat CSV file. Each object becomes a row and each property becomes a column. Nested objects and arrays are flattened into columns with dotted and indexed names such as `address.city` and `phones[0].number`.

## Requirements

PowerShell. The script has been tested with PowerShell 7.

- **Windows:** PowerShell is already installed. To get PowerShell 7, run `winget install --id Microsoft.PowerShell`.
- **macOS:** PowerShell is not included and must be installed first. See [Running on macOS](#running-on-macos).

## Usage

Open a PowerShell window in the folder that contains the script and run:

```powershell
.\JsonToFlatCsv.ps1 -InputFile addresses.json
```

This writes `addresses.csv` next to the input file. To choose the output file yourself:

```powershell
.\JsonToFlatCsv.ps1 -InputFile addresses.json -OutputFile results.csv
```

| Parameter | Required | Description |
| --- | --- | --- |
| `-InputFile` | Yes | Path to the JSON file. |
| `-OutputFile` | No | Path for the CSV file. Defaults to the input path with a `.csv` extension. An existing file is overwritten. |

The parameters are also positional, so `.\JsonToFlatCsv.ps1 addresses.json results.csv` works too.

If Windows reports that running scripts is disabled on this system, allow scripts for your user account once and then run the command again:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

## Running on macOS

Install PowerShell with [Homebrew](https://brew.sh):

```bash
brew install powershell
```

Then run the script from Terminal through `pwsh`, using a forward slash in the path:

```bash
pwsh ./JsonToFlatCsv.ps1 -InputFile addresses.json
pwsh ./JsonToFlatCsv.ps1 -InputFile addresses.json -OutputFile results.csv
```

The Windows form `.\JsonToFlatCsv.ps1` does not work in the macOS Terminal. The parameters and the output are the same on both systems.

## Input

The JSON file should hold an array of objects. A single top-level object is also accepted and produces one row. The objects do not need to share the same properties.

`addresses.json` is a sample file with 10 entries that covers nested objects, arrays of objects, arrays of text and `null` values.

## How values are flattened

| JSON | CSV columns |
| --- | --- |
| Simple value: `"id": 1` | `id` |
| Nested object: `"name": { "first": "Alice" }` | `name.first` |
| Deeper nesting: `"address": { "geo": { "lat": 39.78 } }` | `address.geo.lat` |
| Array of objects: `"phones": [ { "type": "mobile" } ]` | `phones[0].type`, `phones[1].type`, and so on |
| Array of text, decimals or booleans: `"tags": ["home", "billing"]` | `tags`, with the values joined as `home, billing` |
| `null` or an empty array | The column is present and the cell is empty |

For example, this entry:

```json
{
  "id": 1,
  "name": { "first": "Alice", "last": "Nguyen" },
  "address": { "city": "Springfield", "geo": { "lat": 39.7817, "lng": -89.6501 } },
  "phones": [ { "type": "mobile", "number": "217-555-0142" } ],
  "tags": ["home", "billing"]
}
```

becomes:

```csv
"id","name.first","name.last","address.city","address.geo.lat","address.geo.lng","phones[0].type","phones[0].number","tags"
"1","Alice","Nguyen","Springfield","39.7817","-89.6501","mobile","217-555-0142","home, billing"
```

## Output format

- The columns are the union of every property found across all objects, in the order each one is first seen. A row that lacks a property gets an empty cell.
- Every header and value is wrapped in double quotes, and quotes inside values are doubled.
- The file is written as UTF-8 without a byte order mark.
- Booleans are written as `True` and `False`.
- Text that looks like an ISO date and time, such as `2026-12-10T15:00:00Z`, is read as a date and written in the system's date format, for example `12/10/2026 15:00:00`.
- An empty JSON array produces an empty CSV file and a warning.

## Known limitations

These were observed with PowerShell 7.

- An array of whole numbers, such as `[1, 2, 3]`, stops the script with an error. Arrays of decimals, text and booleans work.
- An array of arrays, such as `[[1, 2], [3]]`, also stops the script with an error.
- When the input holds only one object, the final "row(s) written" message reports the number of columns instead of 1. The CSV itself is correct.
