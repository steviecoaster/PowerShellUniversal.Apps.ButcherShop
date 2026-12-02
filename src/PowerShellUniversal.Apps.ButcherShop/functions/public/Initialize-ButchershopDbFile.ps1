function Initialize-ButchershopDbFile {
    [CmdletBinding()]
    Param(
        [Parameter(Mandatory)]
        [String]
        $DatabaseFile
    )
    
    if(-not (Test-Path $DatabaseFile)) {
        $null = New-Item $DatabaseFile -ItemType File -Force
    }
}