[CmdletBinding()]
Param()

end {
    $theme = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'theme.psd1')
    $globalStyles = [ordered]@{}
    foreach ($block in $theme.components.MuiCssBaseline.styleOverrides) {
        foreach ($selector in $block.Keys) {
            $globalStyles[$selector] = $block[$selector]
        }
    }
    $theme.components.MuiCssBaseline.styleOverrides = $globalStyles
    # PSU adapts legacy themes and discards the modern components property.
    $styleOverrides = @{}
    foreach ($component in $theme.components.Keys) {
        $styleOverrides[$component] = $theme.components[$component].styleOverrides
    }
    $theme.light.styleOverrides = $styleOverrides
    $theme.dark.styleOverrides = $styleOverrides
    $navigation = {
        New-UDList -Content {
            New-UDListItem -Label 'Home' -Icon (New-UDIcon -Icon Home) -OnClick { Invoke-UDRedirect -Url '/' }
            New-UDListItem -Label 'Book Slot' -Icon (New-UDIcon -Icon Calendar) -OnClick { Invoke-UDRedirect -Url '/book' }
            New-UDListItem -Label 'Know Your Cuts' -OnClick { Invoke-UDRedirect -Url '/cuts' }
            New-UDProtect -Role @('ButcherShop','Administrator') -Content {
                New-UDListItem -Label 'Calendar' -Icon (New-UDIcon -Icon Calendar) -OnClick { Invoke-UDRedirect -Url '/calendar' }
                New-UDListItem -Label 'Slot Admin' -OnClick { Invoke-UDRedirect -Url '/slotadmin' }
            }
        }
    }

    $app = @{
        Title            = 'Butcher Shop'
        Pages            = @($homepage, $book, $cuts, $calendar, $cutorder, $slotadmin, $settings)
        LoadNavigation   = $navigation
        NavigationLayout = 'Temporary'
        Theme            = @{ light = $theme.light; dark = $theme.dark }
        HeaderBackgroundColor = $theme.header.backgroundColor
        HeaderColor      = $theme.header.color
        HeaderContent    = {
            New-UDElement -Tag a -Attributes @{ href = '/butchershop'; className = 'grf-header-brand' } -Content {
                New-UDElement -Tag img -Attributes @{ src = '/butchershop/images/GRF-CustomMeats-Dark.svg'; alt = 'Gundy Ridge Farms Custom Meats'; width = 104; height = 52 }
            }
            New-UDProtect -Role Administrator -Content {
                New-UDIconButton -Id 'butchershop-settings' -Icon (New-UDIcon -Icon Gear) -Href '/butchershop/settings' -Aria { New-UDAriaAttribute -Label -Value 'App settings' }
            }
        }
    }

    New-UDApp @app
}