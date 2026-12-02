# Dot source all public and private functions (cross-platform paths)
$Public = @( Get-ChildItem -Path (Join-Path $PSScriptRoot 'functions' 'public' '*.ps1') -Recurse -ErrorAction SilentlyContinue )
$Private = @( Get-ChildItem -Path (Join-Path $PSScriptRoot 'functions' 'private' '*.ps1') -ErrorAction SilentlyContinue )

# Dot source the functions so helper functions are available for initialization
foreach ($import in @($Public + $Private)) {
    try {
        . $import.FullName
    }
    catch {
        Write-Error -Message "Failed to import function $($import.FullName): $_"
    }
}

# Load Schema.sql from module package
$SchemaPath = Join-Path $PSScriptRoot 'data' 'Database-Schema.sql'
if (-not (Test-Path $SchemaPath)) {
    throw "Database-Schema.sql not found at: $SchemaPath"
}

# Pick a simple, stable data path based on OS
# Windows: $env:ProgramData\ButcherShop
# Linux:   $env:HOME/ButcherShop  (PSU runs under the service user; writable)
if ($IsWindows) {
    $BasePath = Join-Path $env:ProgramData 'ButcherShop'
}
elseif ($IsLinux) {
    if (-not $env:HOME) {
        throw "Linux detected but `$env:HOME is not set. Cannot determine ButcherShop data folder."
    }
    $BasePath = Join-Path $env:HOME 'ButcherShop'
}
else {
    # Fallback for other platforms
    $BasePath = Join-Path ([System.IO.Path]::GetTempPath()) 'ButcherShop'
}

# Define stable database path
$script:DatabasePath = Join-Path $BasePath 'ButcherShop.db'
$script:CalendarDatabasePath = Join-Path (Split-Path -Parent $script:DatabasePath) 'CalendarKit.db'

# Create directories if missing
if (-not (Test-Path $BasePath)) {
    $null = New-Item -Path $BasePath -ItemType Directory -Force
}

# Initialize DB + schema (idempotent)
# Ensure the sqlite utilities module is loaded (this provides Initialize-DbFile and Initialize-Database).
try {
    if (-not (Get-Module -Name 'PowerShellUniversal.Utilities.SQLite')) {
        Import-Module 'PowerShellUniversal.Utilities.SQLite' -ErrorAction Stop
    }
}
catch {
    Write-Verbose "Failed to import PowerShellUniversal.Utilities.SQLite. DB initialization helpers may be unavailable. $_"
}

$hasInitDbFile = [bool](Get-Command Initialize-DbFile -ErrorAction SilentlyContinue)
$hasInitDatabase = [bool](Get-Command Initialize-Database -ErrorAction SilentlyContinue)

if ($hasInitDbFile -and $hasInitDatabase) {
    Initialize-DbFile -Database $script:DatabasePath
    Initialize-Database -Schema $SchemaPath -Database $script:DatabasePath
}
else {
    # Dev-friendly fallback: use sqlite3 CLI to apply schema when PSU utilities aren't installed.
    if (-not (Get-Command sqlite3 -ErrorAction SilentlyContinue)) {
        Write-Warning "sqlite3 CLI not found and PowerShellUniversal.Utilities.SQLite isn't available. DB won't be initialized automatically."
    }
    else {
        if (-not (Test-Path $script:DatabasePath)) {
            # Create an empty file so Invoke-UniversalSQLiteQuery (and sqlite) have something to open.
            $null = New-Item -Path $script:DatabasePath -ItemType File -Force
        }

        # Apply the full schema file. It's idempotent (CREATE TABLE IF NOT EXISTS ...)
        # Use .read so it works even when the schema contains BEGIN/COMMIT etc.
        try {
            (".read {0}" -f $SchemaPath) | sqlite3 $script:DatabasePath | Out-Null
        }
        catch {
            Write-Warning "Failed to apply DB schema via sqlite3 fallback. $_"
        }
    }
}