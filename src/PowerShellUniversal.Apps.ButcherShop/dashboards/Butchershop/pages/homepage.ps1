$homepage = New-UDPage -Name 'Home' -Url '/' -Content {
    New-UDElement -Tag div -Attributes @{ className = 'grf-home' } -Content {
        New-UDElement -Tag section -Attributes @{ className = 'grf-hero' } -Content {
            New-UDElement -Tag img -Attributes @{
                src       = '/butchershop/images/GRF-CustomMeats-Dark.svg'
                alt       = 'Gundy Ridge Farms Custom Meats'
                className = 'grf-hero-logo'
                width     = 2000
                height    = 1000
            }
            New-UDElement -Tag div -Content {
                New-UDElement -Tag div -Attributes @{ className = 'grf-eyebrow' } -Content { 'Farm raised. Custom cut. Since 2018.' }
                New-UDElement -Tag h1 -Content { 'Good meat starts with a good plan.' }
                New-UDElement -Tag p -Content { "We raise 'em, you eat 'em. Book your processing date, choose your cuts, and leave the rest to your butcher." }
                New-UDElement -Tag div -Attributes @{ className = 'grf-hero-actions' } -Content {
                    New-UDButton -Text 'Book a processing date' -ClassName 'grf-primary' -Href '/butchershop/book'
                    New-UDProtect -Role @('ButcherShop', 'Administrator') -Content {
                        New-UDButton -Text 'View calendar' -Variant outlined -ClassName 'grf-secondary' -Href '/butchershop/calendar'
                    }
                }
                New-UDElement -Tag div -Attributes @{ className = 'grf-partners' } -Content {
                    New-UDElement -Tag p -Attributes @{ className = 'grf-partner-label' } -Content { 'Proudly partnering with' }
                    New-UDElement -Tag p -Content {
                        New-UDElement -Tag strong -Content { "Don's Custom Meats" }
                        ' (Waynesburg) & '
                        New-UDElement -Tag strong -Content { "McConnell's Farm Market" }
                        ' (Richmond)'
                    }
                }
            }
        }
        New-UDElement -Tag div -Attributes @{ className = 'grf-section-title' } -Content {
            New-UDTypography -Text 'Faithfully raised. Gratefully shared.' -Variant h5 -Style @{ fontWeight = 700; marginBottom = '6px' }
            New-UDElement -Tag div -Attributes @{ className = 'grf-muted' } -Content {
                New-UDElement -Tag em -Content { 'Serving others through good stewardship — 1 Peter 4:10' }
            }
        }
        New-UDElement -Tag div -Attributes @{ className = 'grf-cards' } -Content {
            New-UDCard -Content {
                New-UDElement -Tag div -Attributes @{ className = 'grf-step' } -Content { '01' }
                New-UDTypography -Text 'Reserve your date' -Variant h6 -Style @{ fontWeight = 650; marginBottom = '10px' }
                New-UDElement -Tag div -Attributes @{ className = 'grf-muted' } -Content { 'Choose beef or hog, whole or half, and an available date at your preferred shop.' }
            }
            New-UDCard -Content {
                New-UDElement -Tag div -Attributes @{ className = 'grf-step' } -Content { '02' }
                New-UDTypography -Text 'Make it your own' -Variant h6 -Style @{ fontWeight = 650; marginBottom = '10px' }
                New-UDElement -Tag div -Attributes @{ className = 'grf-muted' } -Content { 'Open the private cutting-sheet link in your confirmation email. Tell us how you like your steaks, roasts, sausage, and more.' }
                New-UDButton -Text 'Know your cuts' -Variant text -Href '/butchershop/cuts'
            }
            New-UDCard -Content {
                New-UDElement -Tag div -Attributes @{ className = 'grf-step' } -Content { '03' }
                New-UDTypography -Text 'Ready for processing' -Variant h6 -Style @{ fontWeight = 650; marginBottom = '10px' }
                New-UDElement -Tag div -Attributes @{ className = 'grf-muted' } -Content { 'Review your confirmation for the date and shop details. Reopen your private link any time before it expires to review or update your cuts.' }
            }
        }
        New-UDProtect -Role @('ButcherShop', 'Administrator') -Content {
            New-UDElement -Tag div -Attributes @{ className = 'grf-staff' } -Content {
                New-UDElement -Tag div -Content {
                    New-UDTypography -Text 'Shop workspace' -Variant h6 -Style @{ fontWeight = 650 }
                    New-UDElement -Tag div -Attributes @{ className = 'grf-muted' } -Content { 'Manage capacity, appointments, confirmation emails, and printable cutorders.' }
                }
                New-UDButton -Text 'Open Slot Admin' -Variant outlined -Href '/butchershop/slotadmin'
            }
        }
        New-UDElement -Tag footer -Attributes @{ className = 'grf-footer' } -Content {
            New-UDElement -Tag div -Attributes @{ className = 'grf-footer-contact' } -Content {
                New-UDElement -Tag span -Content { '123 Example Farm Lane, Sampletown, OH 00000' }
                New-UDElement -Tag a -Attributes @{ href = 'tel:+12025550142' } -Content { '(202) 555-0142' }
                New-UDElement -Tag a -Attributes @{ href = 'mailto:hello@example.com' } -Content { 'hello@example.com' }
            }
        }
    }
}
