# ===========================
# ButcherShop API Exerciser
# ===========================

# Base PSU app URL
$BaseUrl = "https://psu.willywonka.dev"

# Choose an order to test with
$OrderId = 11

# Optional: headers (add auth here if needed)
$Headers = @{
  "Accept" = "application/json"
  # "Authorization" = "Bearer YOUR_TOKEN"
}

# ---------------------------
# Helper: Invoke API safely
# ---------------------------
function Invoke-ButcherApi {
  param(
    [Parameter(Mandatory)][ValidateSet("GET","POST","PUT","DELETE")] [string] $Method,
    [Parameter(Mandatory)] [string] $Path,
    [object] $Body = $null
  )

  $uri = "$BaseUrl$Path"

  Write-Host ""
  Write-Host "=== $Method $uri ===" -ForegroundColor Cyan

  try {
    if ($null -ne $Body) {
      $json = $Body | ConvertTo-Json -Depth 50
      Write-Host "Payload:" -ForegroundColor DarkGray
      Write-Host $json -ForegroundColor DarkGray

      $res = Invoke-RestMethod -Method $Method -Uri $uri -Headers $Headers -ContentType "application/json" -Body $json
    } else {
      $res = Invoke-RestMethod -Method $Method -Uri $uri -Headers $Headers
    }

    Write-Host "Response:" -ForegroundColor Green
    $res | ConvertTo-Json -Depth 50 | Write-Host

    return $res
  }
  catch {
    Write-Host "ERROR:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red

    if ($_.ErrorDetails -and $_.ErrorDetails.Message) {
      Write-Host "ErrorDetails:" -ForegroundColor Red
      Write-Host $_.ErrorDetails.Message -ForegroundColor Red
    }

    throw
  }
}

# ===========================
# 1) GET Order
# ===========================
$order = Invoke-ButcherApi -Method GET -Path "/api/orders/$OrderId"

# ===========================
# 2) GET CutSheet (may be null)
# ===========================
$cutSheet = Invoke-ButcherApi -Method GET -Path "/api/orders/$OrderId/cutsheet"

# ===========================
# 3) POST Save Draft CutSheet
# ===========================
# NOTE: This payload matches the endpoint mapping for DonBeefCutSheets.
# If the endpoint rejects saving because the order isn't Don/Beef, you'll see it here.
$payload = @{
  cutFor = "Jacob Gonzalez"
  phone  = "(206) 350-7969"
  beefFrom = "Gundy Ridge Farms"

  ribSteakThicknessIn = 1.0
  ribSteakPerPackage  = 2
  ribEyeThicknessIn   = 1.25
  ribEyePerPackage    = 2

  ribRoastChoice      = "No"
  ribRoastLbsPerRoast = $null

  chuckRoastLbsPerRoast = 3.0
  armEnglishRoastLbsPerRoast = 3.0

  beefShortRibsChoice = "Some"
  beefShortRibsLbsPerPackage = 2.0
  beefShortRibsPackagesWanted = 3

  specialInstructions = "Please label with customer name + OrderId."
}

$saved = Invoke-ButcherApi -Method POST -Path "/api/orders/$OrderId/cutsheet" -Body $payload

# ===========================
# 4) GET CutSheet Again (should now exist)
# ===========================
$cutSheetAfterSave = Invoke-ButcherApi -Method GET -Path "/api/orders/$OrderId/cutsheet"

# ===========================
# 5) Finalize (locks edits)
# ===========================
$finalized = Invoke-ButcherApi -Method POST -Path "/api/orders/$OrderId/cutsheet/finalize" -Body @{}

# ===========================
# 6) Try saving again AFTER finalize (should fail with 409)
# ===========================
try {
  $payload.specialInstructions = "Trying to update after finalize (should fail)."
  $shouldFail = Invoke-ButcherApi -Method POST -Path "/api/orders/$OrderId/cutsheet" -Body $payload
} catch {
  Write-Host ""
  Write-Host "✅ Expected failure after finalize. (Your lock enforcement is working.)" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Done." -ForegroundColor Cyan
