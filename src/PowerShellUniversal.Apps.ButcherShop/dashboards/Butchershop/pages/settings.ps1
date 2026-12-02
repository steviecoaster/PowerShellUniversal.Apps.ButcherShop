$settings = New-UDPage -Name Settings -Url '/settings' -Role Administrator -Content {
    New-UDProtect -Role Administrator -Content {
        New-UDElement -Tag div -Attributes @{ className = 'bs-settings' } -Content {
            New-UDElement -Tag div -Attributes @{ className = 'bs-settings-heading' } -Content {
                New-UDIcon -Icon Gear -Size 2x
                New-UDElement -Tag div -Content {
                    New-UDTypography -Text 'App settings' -Variant h4 -Style @{ fontWeight = 700 }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-settings-muted' } -Content { 'Manage email and customer links. Administrator access only.' }
                }
            }
            New-UDElement -Tag div -Attributes @{ className = 'bs-settings-grid' } -Content {
                New-UDCard -Content {
                    New-UDTypography -Text 'Resend API key' -Variant h6 -Style @{ fontWeight = 600 }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-settings-muted' } -Content { 'Stored as the ResendKey PSU secret. The current key is never shown; leaving this field blank keeps it unchanged.' }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-settings-field' } -Content {
                        New-UDTextbox -Id 'settings-resend-key' -Label 'New API key' -Type password -Attributes @{ autoComplete = 'new-password' } -FullWidth
                    }
                    New-UDButton -Text 'Update API key' -ShowLoading -OnClick {
                        try {
                            if (@($Roles) -notcontains 'Administrator') { throw 'Administrator access is required.' }
                            $newKey = [string](Get-UDElement -Id 'settings-resend-key').Value
                            if ([string]::IsNullOrWhiteSpace($newKey)) { throw 'Enter a new key to update it. The existing key has not been changed.' }
                            Set-BSSettingSecret -Name ResendKey -Value $newKey -ErrorAction Stop
                            Set-UDElement -Id 'settings-resend-key' -Properties @{ value = '' }
                            Show-UDToast -Message 'Resend API key saved in PSU Secrets.' -Duration 5000
                        }
                        catch { Show-UDToast -Message $_.Exception.Message -BackgroundColor '#fef3f2' -MessageColor '#b42318' -Duration 8000 }
                        finally { $newKey = $null }
                    }
                }
                New-UDCard -Content {
                    New-UDTypography -Text 'Customer link origin' -Variant h6 -Style @{ fontWeight = 600 }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-settings-muted' } -Content { 'The public HTTPS address for both shops, including the PSU hostname. New emails use this address; existing emails are unchanged.' }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-settings-field' } -Content {
                        $publicUrl = ''
                        try { $publicUrl = Get-BSSettingSecret -Name ButcherShopPublicUrl -Default 'https://psu.willywonka.dev' }
                        catch { New-UDAlert -Severity error -Text $_.Exception.Message }
                        New-UDTextbox -Id 'settings-public-url' -Label 'Public URL' -Value $publicUrl -HelperText 'PSU secret: ButcherShopPublicUrl' -FullWidth
                    }
                    New-UDButton -Text 'Save public URL' -ShowLoading -OnClick {
                        try {
                            Set-BSSettingSecret -Name ButcherShopPublicUrl -Value ([string](Get-UDElement -Id 'settings-public-url').Value) -ErrorAction Stop
                            Show-UDToast -Message 'Public URL saved. New confirmation emails will use it.' -Duration 5000
                        }
                        catch { Show-UDToast -Message $_.Exception.Message -BackgroundColor '#fef3f2' -MessageColor '#b42318' -Duration 8000 }
                    }
                }
                New-UDCard -Content {
                    New-UDTypography -Text 'Sender domain' -Variant h6 -Style @{ fontWeight = 600 }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-settings-muted' } -Content { 'Confirmation emails send from Orders <orders@your-domain>. Verify this domain in Resend before using it.' }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-settings-field' } -Content {
                        $emailDomain = ''
                        try { $emailDomain = Get-BSSettingSecret -Name ButcherShopEmailDomain -Default 'willywonka.dev' }
                        catch { New-UDAlert -Severity error -Text $_.Exception.Message }
                        New-UDTextbox -Id 'settings-email-domain' -Label 'Email domain' -Value $emailDomain -HelperText 'PSU secret: ButcherShopEmailDomain' -FullWidth
                    }
                    New-UDButton -Text 'Save sender domain' -ShowLoading -OnClick {
                        try {
                            Set-BSSettingSecret -Name ButcherShopEmailDomain -Value ([string](Get-UDElement -Id 'settings-email-domain').Value) -ErrorAction Stop
                            Show-UDToast -Message 'Sender domain saved. Verify it in Resend before sending.' -Duration 5000
                        }
                        catch { Show-UDToast -Message $_.Exception.Message -BackgroundColor '#fef3f2' -MessageColor '#b42318' -Duration 8000 }
                    }
                }
            }
            New-UDElement -Tag div -Attributes @{ className = 'bs-settings-note bs-settings-muted' } -Content {
                'Settings are stored in PSU vaults, not the ButcherShop database or source files. New settings use the Database vault; existing secrets keep their vault. Defaults are https://psu.willywonka.dev and willywonka.dev until saved. If your PSU environment caches secrets, restart ButcherShop after changes.'
            }
        }
    }
}
