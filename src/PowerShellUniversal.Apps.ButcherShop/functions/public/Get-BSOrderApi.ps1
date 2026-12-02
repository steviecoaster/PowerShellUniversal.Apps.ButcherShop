function Get-BSOrderApi {
  [CmdletBinding()]
  param([int]$orderId)

  $order = Get-OrderRow -OrderId $orderId
  if (-not $order) {
    return (New-ApiError -StatusCode 404 -Message "Order not found.")
  }

  @{ ok = $true; order = $order } | ConvertTo-Json -Depth 20
}