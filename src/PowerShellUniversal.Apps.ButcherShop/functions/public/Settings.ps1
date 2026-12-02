function New-UDProtect {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string[]]$Role, [Parameter(Mandatory)][scriptblock]$Content)
    Protect-UDSection -Role $Role -Content $Content
}

function ConvertTo-BSPublicUrl {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Value)
    $uri = $null
    if (-not [uri]::TryCreate($Value.Trim(), [UriKind]::Absolute, [ref]$uri) -or
        $uri.Scheme -ne 'https' -or $uri.AbsolutePath -ne '/' -or $uri.Query -or $uri.Fragment -or $uri.UserInfo -or
        $uri.HostNameType -ne [UriHostNameType]::Dns) {
        throw 'Public URL must be an HTTPS origin, such as https://psu.willywonka.dev, with no path, query or credentials.'
    }
    $uri.GetLeftPart([UriPartial]::Authority)
}

function ConvertTo-BSEmailDomain {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Value)
    $domain = $Value.Trim().ToLowerInvariant()
    if ($domain.Length -gt 253 -or $domain -notmatch '^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z](?:[a-z0-9-]{0,61}[a-z0-9])?$') {
        throw 'Email domain must be a DNS domain such as willywonka.dev, without https://, an address or a path.'
    }
    $domain
}

function Get-BSSettingSecret {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('ResendKey','ButcherShopPublicUrl','ButcherShopEmailDomain')][string]$Name,
        [string]$Default
    )
    try { $variable = Get-PSUVariable -Name $Name -Integrated -ErrorAction Stop }
    catch {
        Write-Error -Message "Reading PSU secret metadata $Name failed ($($_.Exception.GetType().Name))." -ErrorAction Continue
        throw "Unable to read the $Name PSU secret. Check PSU server logs."
    }
    if (-not $variable) {
        if ($PSBoundParameters.ContainsKey('Default')) { return $Default }
        throw "Configure the $Name PSU secret in Settings before sending email."
    }
    if (-not $variable.Secret -or $variable.MissingSecret) { throw "The $Name PSU secret is unavailable. Update it in Settings." }
    try { $value = Get-Item -LiteralPath "Secret:$Name" -ErrorAction Stop }
    catch {
        Write-Error -Message "Reading PSU secret $Name failed ($($_.Exception.GetType().Name))." -ErrorAction Continue
        throw "Unable to read the $Name PSU secret. Check PSU vault configuration."
    }
    if ($value -isnot [string] -or [string]::IsNullOrWhiteSpace($value)) { throw "The $Name PSU secret must contain a nonempty string." }
    $value
}

function Get-BSEmailSettings {
    [CmdletBinding()]
    param()
    [pscustomobject]@{
        PublicUrl = ConvertTo-BSPublicUrl (Get-BSSettingSecret -Name ButcherShopPublicUrl -Default 'https://psu.willywonka.dev')
        EmailDomain = ConvertTo-BSEmailDomain (Get-BSSettingSecret -Name ButcherShopEmailDomain -Default 'willywonka.dev')
    }
}

function Set-BSSettingSecret {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('ResendKey','ButcherShopPublicUrl','ButcherShopEmailDomain')][string]$Name,
        [Parameter(Mandatory)][string]$Value
    )
    if (@($Roles) -notcontains 'Administrator') { throw 'Only Administrators can change ButcherShop settings.' }
    $valueToSave = switch ($Name) {
        ButcherShopPublicUrl { ConvertTo-BSPublicUrl $Value }
        ButcherShopEmailDomain { ConvertTo-BSEmailDomain $Value }
        ResendKey {
            if ($Value -notmatch '^re_[A-Za-z0-9_-]{10,}$' -or $Value.Length -gt 512) {
                throw 'Enter a valid Resend API key beginning with re_.'
            }
            $Value
        }
    }
    try {
        $existing = Get-PSUVariable -Name $Name -Integrated -ErrorAction Stop
        if ($existing) {
            if (-not $existing.Secret -or $existing.ReadOnly) { throw 'The existing variable must be a writable PSU secret.' }
            $null = Set-PSUVariable -Id $existing.Id -Value $valueToSave -Integrated -ErrorAction Stop
        }
        else {
            $null = New-PSUVariable -Name $Name -Vault Database -Value $valueToSave -Type 'System.String' -Database -Integrated -ErrorAction Stop
        }
        $saved = Get-PSUVariable -Name $Name -Integrated -ErrorAction Stop
        if (-not $saved -or -not $saved.Secret -or $saved.MissingSecret) { throw 'PSU did not confirm the secret was saved.' }
        $storedValue = Get-Item -LiteralPath "Secret:$Name" -ErrorAction Stop
        if ($storedValue -isnot [string] -or $storedValue -cne $valueToSave) { throw 'The secret read-back did not match. Check for environment caching.' }
    }
    catch {
        # Provider errors can include submitted values; never echo them into logs or toasts.
        Write-Error -Message "Saving PSU secret $Name failed ($($_.Exception.GetType().Name))." -ErrorAction Continue
        throw "Unable to save $Name. Check the PSU vault configuration and server logs. No successful save was confirmed."
    }
}
