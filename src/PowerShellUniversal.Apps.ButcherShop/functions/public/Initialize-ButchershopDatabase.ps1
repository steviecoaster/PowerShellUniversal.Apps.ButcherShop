function Initialize-ButchershopDatabase {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Schema,

        [Parameter(Mandatory)]
        [string]$Database
    )

    if (-not (Test-Path $Database)) {
        $dbFolder = Split-Path $Database -Parent
        if ($dbFolder -and -not (Test-Path $dbFolder)) {
            $Null = New-Item -Path $dbFolder -ItemType Directory -Force
        }
        $null = New-Item -Path $Database -ItemType File -Force
    }

    $schemaSql = $null

    if (Test-Path $Schema) {
        $schemaSql = Get-Content -Raw $Schema
    }
    else {
        $schemaSql = $Schema
    }

    if (-not $schemaSql -or $schemaSql.Trim().Length -eq 0) {
        throw "Initialize-ButchershopDatabase: Schema SQL was empty."
    }

    $Null = Invoke-UniversalSQLiteQuery -Path $Database -Query $schemaSql
}