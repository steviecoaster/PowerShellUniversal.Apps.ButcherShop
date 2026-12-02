function Get-BSPortionUnits {
    param([Parameter(Mandatory)][ValidateSet('Whole', 'Half')][string]$Portion)
    switch ($Portion) {
        Whole { 4 }
        Half { 2 }
    }
}
