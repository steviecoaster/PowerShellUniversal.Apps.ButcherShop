function Invoke-BSSchedulingQuery {
    [CmdletBinding()]
    param([string]$Query, [string]$Path = $script:DatabasePath)
    $sqlite = Get-Command sqlite3 -CommandType Application -ErrorAction Stop | Select-Object -First 1
    $output = @(".timeout 5000`nPRAGMA foreign_keys=ON;`n$Query" | & $sqlite.Source -batch -bail -json $Path 2>&1)
    if ($LASTEXITCODE -ne 0) {
        throw "ButcherShop database operation failed: $($output -join "`n")"
    }
    if ($output.Count) { ConvertFrom-Json -InputObject ($output -join "`n") -ErrorAction Stop }
}

function ConvertTo-BSSqlText {
    param([AllowNull()][string]$Value)
    "'" + $Value.Replace("'", "''") + "'"
}
