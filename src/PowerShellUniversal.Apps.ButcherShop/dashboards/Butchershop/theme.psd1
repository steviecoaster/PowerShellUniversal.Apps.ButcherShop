@{
    header = @{ backgroundColor = '#18221a'; color = '#edf4e8' }
    components = @{
        MuiButton = @{
            styleOverrides = @{
                root = @{ borderRadius = '10px'; textTransform = 'none'; fontWeight = 650; boxShadow = 'none' }
            }
        }
        MuiCard = @{
            styleOverrides = @{ root = @{ borderRadius = '18px' } }
        }
        MuiOutlinedInput = @{
            styleOverrides = @{ root = @{ borderRadius = '10px' } }
        }
        MuiTableHead = @{
            styleOverrides = @{ root = @{ backgroundColor = 'rgba(145,198,61,.08)' } }
        }
        MuiCssBaseline = @{
            # Keep responsive overrides after base styles; hashtable key order is not guaranteed.
            styleOverrides = @(
                @{
                    '.grf-header-brand' = @{ display = 'inline-flex'; alignItems = 'center'; backgroundColor = '#18221a'; borderRadius = '8px'; padding = '4px 12px'; marginRight = '12px' }
                    '.grf-header-brand img' = @{ objectFit = 'contain'; display = 'block' }
                    '#butchershop-settings' = @{ color = '#edf4e8' }
                    '#butchershop-settings:hover' = @{ color = '#b2d978'; backgroundColor = 'rgba(145,198,61,.12)' }
                    '.grf-home' = @{ maxWidth = '1240px'; margin = '0 auto'; padding = '28px 24px 48px' }
                    '.grf-guide' = @{ maxWidth = '1120px'; margin = '0 auto'; padding = '28px 24px 48px'; lineHeight = 1.75; overflowWrap = 'anywhere' }
                    '.grf-guide, .grf-guide *' = @{ boxSizing = 'border-box' }
                    '.grf-guide h1' = @{ fontSize = 'clamp(28px, 4vw, 42px)'; lineHeight = 1.2; margin = '0 0 16px' }
                    '.grf-guide h2' = @{ fontSize = '26px'; lineHeight = 1.3; margin = '0 0 14px' }
                    '.grf-guide h3' = @{ fontSize = '19px'; lineHeight = 1.4; margin = '0 0 12px' }
                    '.grf-guide p' = @{ margin = '0 0 16px' }
                    '.grf-guide-intro' = @{ borderRadius = '20px'; padding = '32px'; background = 'linear-gradient(120deg, #18221a, #304429)'; color = '#edf4e8' }
                    '.grf-guide-links' = @{ display = 'flex'; flexWrap = 'wrap'; gap = '12px 24px' }
                    '.grf-guide a' = @{ color = 'inherit'; textUnderlineOffset = '4px' }
                    '.grf-guide a:focus-visible' = @{ outline = '2px solid currentColor'; outlineOffset = '4px' }
                    '.grf-guide-note' = @{ marginTop = '24px'; padding = '24px'; border = '1px solid rgba(145,198,61,.35)'; borderRadius = '16px'; backgroundColor = 'rgba(145,198,61,.07)' }
                    '.grf-guide-section' = @{ marginTop = '36px'; scrollMarginTop = '90px' }
                    '.grf-guide-grid' = @{ display = 'grid'; gridTemplateColumns = 'repeat(2, minmax(0, 1fr))'; gap = '20px' }
                    '.grf-guide-grid .MuiCard-root' = @{ margin = 0; minWidth = 0 }
                    '.grf-guide-grid .MuiCardContent-root' = @{ padding = '24px' }
                    '.grf-guide li' = @{ marginBottom = '12px' }
                    '.grf-guide ul, .grf-guide ol' = @{ paddingLeft = '24px' }
                    '.grf-guide dt' = @{ fontWeight = 700; marginTop = '22px' }
                    '.grf-guide dd' = @{ margin = '6px 0 0' }
                    '.grf-home, .grf-home *, .grf-booking, .grf-booking *' = @{ boxSizing = 'border-box' }
                    '.grf-hero' = @{ display = 'grid'; gridTemplateColumns = '1fr 1fr'; gap = '48px'; alignItems = 'center'; padding = '48px'; borderRadius = '24px'; background = 'radial-gradient(ellipse at top right, #344a26 0%, #18221a 55%, #111813 100%)'; color = '#fff'; overflow = 'hidden' }
                    '.grf-hero-logo' = @{ width = '100%'; maxWidth = '460px'; height = 'auto'; display = 'block'; margin = 'auto'; borderRadius = '16px'; background = '#000'; padding = '12px' }
                    '.grf-eyebrow' = @{ fontSize = '11px'; fontWeight = 700; letterSpacing = '.16em'; textTransform = 'uppercase'; color = '#a7d666'; marginBottom = '14px' }
                    '.grf-hero h1' = @{ fontSize = 'clamp(30px, 3.5vw, 46px)'; lineHeight = 1.12; margin = '0 0 18px'; fontWeight = 750; letterSpacing = '-.025em' }
                    '.grf-hero p' = @{ color = '#d4ded1'; lineHeight = 1.75; margin = 0 }
                    '.grf-hero-actions' = @{ display = 'flex'; gap = '12px'; flexWrap = 'wrap'; marginTop = '26px' }
                    '.grf-home .MuiButton-root' = @{ textTransform = 'none'; fontWeight = 650; borderRadius = '10px'; padding = '11px 20px' }
                    '.grf-hero .grf-primary' = @{ background = '#91c63d'; color = '#16200f' }
                    '.grf-hero .grf-primary:hover' = @{ background = '#a6d45e' }
                    '.grf-hero .grf-secondary' = @{ color = '#fff'; borderColor = '#83977b' }
                    '.grf-partners' = @{ marginTop = '26px'; paddingTop = '22px'; borderTop = '1px solid #4c6144' }
                    '.grf-partners .grf-partner-label' = @{ color = '#a7d666'; fontSize = '12px'; fontWeight = 700; letterSpacing = '.08em'; textTransform = 'uppercase'; marginBottom = '8px' }
                    '.grf-partners strong' = @{ color = '#edf4e8'; fontWeight = 650 }
                    '.grf-section-title' = @{ margin = '36px 0 18px' }
                    '.grf-home .grf-muted' = @{ opacity = .72; lineHeight = 1.7 }
                    '.grf-cards' = @{ display = 'grid'; gridTemplateColumns = 'repeat(3, minmax(0, 1fr))'; gap = '20px' }
                    '.grf-home .MuiCard-root, .bs-scheduling .MuiCard-root' = @{ borderRadius = '18px'; boxShadow = '0 3px 18px rgba(0,0,0,.06)'; margin = 0; height = '100%' }
                    '.grf-home .MuiCardContent-root' = @{ padding = '26px' }
                    '.grf-step' = @{ width = '36px'; height = '36px'; borderRadius = '11px'; background = '#e9f2de'; color = '#3e641c'; display = 'flex'; alignItems = 'center'; justifyContent = 'center'; fontWeight = 750; marginBottom = '18px' }
                    '.grf-staff' = @{ marginTop = '26px'; padding = '22px 26px'; border = '1px solid rgba(128,128,128,.25)'; borderRadius = '16px'; display = 'flex'; justifyContent = 'space-between'; alignItems = 'center'; gap = '20px'; flexWrap = 'wrap' }
                    '.grf-footer' = @{ marginTop = '32px'; paddingTop = '24px'; borderTop = '1px solid rgba(128,128,128,.25)'; textAlign = 'center'; fontSize = '13px' }
                    '.grf-footer p' = @{ opacity = .72; margin = '8px 0 16px' }
                    '.grf-footer-contact' = @{ display = 'flex'; justifyContent = 'center'; flexWrap = 'wrap'; gap = '12px 24px'; lineHeight = 1.7 }
                    '.grf-footer a' = @{ color = 'inherit'; textUnderlineOffset = '3px'; overflowWrap = 'anywhere' }
                    '.grf-booking' = @{ maxWidth = '1040px'; margin = '0 auto'; padding = '32px 24px 48px' }
                    '.grf-booking-intro' = @{ display = 'grid'; gridTemplateColumns = '180px 1fr'; gap = '28px'; alignItems = 'center'; marginBottom = '28px'; padding = '28px 32px'; borderRadius = '20px'; background = 'linear-gradient(120deg, #18221a, #304429)'; color = '#edf4e8' }
                    '.grf-booking-intro p' = @{ color = '#d4ded1' }
                    '.grf-booking-brand' = @{ display = 'block'; width = '180px'; maxWidth = '100%'; height = 'auto'; padding = '10px'; borderRadius = '12px'; background = '#000' }
                    '.butcher-stepper-wrapper' = @{ display = 'flex'; justifyContent = 'center' }
                    '.butcher-stepper-wrapper > div' = @{ width = '100%'; minWidth = 0 }
                    '.butcher-stepper-card' = @{ width = '100%'; maxWidth = 'none' }
                    '.butcher-stepper-card.psu-stepper-card' = @{ borderRadius = '20px'; boxShadow = '0 6px 28px rgba(0,0,0,.08)' }
                    '.butcher-stepper-card > .MuiCardContent-root' = @{ padding = '32px' }
                    '.grf-booking .MuiFormControl-root' = @{ width = '100%'; minWidth = 0 }
                    '.grf-booking .MuiTypography-root' = @{ overflowWrap = 'anywhere' }
                    '.grf-booking .MuiStepper-root' = @{ padding = '0 0 28px' }
                    '.grf-booking .MuiStepLabel-label' = @{ fontSize = '13px' }
                    '.grf-booking .grf-step-note' = @{ border = '1px solid rgba(145,198,61,.25)'; borderLeft = '4px solid #91c63d'; borderRadius = '12px'; padding = '18px 20px'; marginBottom = '24px'; background = 'rgba(145,198,61,.07)' }
                    '.grf-booking .grf-animal-fields' = @{ display = 'grid'; gridTemplateColumns = 'repeat(3, minmax(0, 1fr))'; gap = '24px' }
                    '.butcher-stepper-card .MuiInputBase-root' = @{ borderRadius = '10px' }
                    '.butcher-stepper-card .MuiButton-root' = @{ borderRadius = '10px'; textTransform = 'none'; padding = '10px 22px' }
                    '.bs-settings' = @{ maxWidth = '1080px'; margin = '0 auto'; padding = '28px 24px' }
                    '.bs-settings .bs-settings-heading' = @{ display = 'flex'; gap = '16px'; alignItems = 'center'; marginBottom = '28px' }
                    '.bs-settings .bs-settings-muted, .bs-scheduling .bs-muted' = @{ opacity = .7; lineHeight = 1.6 }
                    '.bs-settings .bs-settings-grid' = @{ display = 'grid'; gridTemplateColumns = 'repeat(2, minmax(0, 1fr))'; gap = '24px' }
                    '.bs-settings .MuiCard-root' = @{ borderRadius = '18px'; margin = 0; boxShadow = '0 3px 18px rgba(0,0,0,.06)' }
                    '.bs-settings .MuiCardContent-root' = @{ padding = '26px' }
                    '.bs-settings .bs-settings-field' = @{ marginTop = '22px' }
                    '.bs-settings .MuiFormControl-root' = @{ width = '100%' }
                    '.bs-settings .MuiInputBase-root' = @{ borderRadius = '10px' }
                    '.bs-settings .MuiButton-root' = @{ marginTop = '18px'; borderRadius = '10px'; textTransform = 'none'; fontWeight = 600; padding = '10px 20px' }
                    '.bs-settings .bs-settings-note' = @{ marginTop = '24px'; padding = '18px 22px'; borderRadius = '12px'; border = '1px solid rgba(128,128,128,.25)' }
                    '.bs-scheduling' = @{ maxWidth = '1440px'; margin = '0 auto'; padding = '24px' }
                    '.bs-scheduling .bs-header' = @{ display = 'flex'; justifyContent = 'space-between'; alignItems = 'center'; gap = '20px'; marginBottom = '28px' }
                    '.bs-scheduling .bs-eyebrow' = @{ fontSize = '11px'; fontWeight = 700; letterSpacing = '.14em'; textTransform = 'uppercase'; opacity = .65; marginBottom = '8px' }
                    '.bs-scheduling .MuiCard-root > .MuiCardContent-root' = @{ padding = '26px' }
                    '.bs-scheduling .bs-section-heading' = @{ marginBottom = '20px' }
                    '.bs-scheduling .bs-fields' = @{ display = 'grid'; gridTemplateColumns = 'repeat(2, minmax(0, 1fr))'; gap = '20px'; alignItems = 'start' }
                    '.bs-scheduling .bs-fields .MuiFormControl-root' = @{ width = '100%'; minWidth = 0 }
                    '.bs-scheduling .bs-fields .MuiInputBase-root' = @{ borderRadius = '10px' }
                    '.bs-scheduling .bs-actions' = @{ display = 'flex'; flexWrap = 'wrap'; gap = '12px'; alignItems = 'center'; marginTop = '24px' }
                    '.bs-scheduling .MuiButton-root' = @{ borderRadius = '10px'; textTransform = 'none'; fontWeight = 600; padding = '10px 20px'; boxShadow = 'none' }
                    '.bs-scheduling .bs-data' = @{ marginTop = '28px' }
                    '.bs-scheduling .bs-stats' = @{ display = 'grid'; gridTemplateColumns = 'repeat(3, minmax(0, 1fr))'; gap = '20px'; marginBottom = '28px' }
                    '.bs-scheduling .bs-stat-value' = @{ fontSize = '32px'; fontWeight = 700; lineHeight = 1.3 }
                    '.bs-scheduling .bs-table' = @{ marginTop = '24px'; overflow = 'hidden' }
                    '.bs-scheduling .bs-table .MuiTableContainer-root' = @{ overflowX = 'auto' }
                    '.bs-scheduling .bs-table th' = @{ fontSize = '11px'; textTransform = 'uppercase'; letterSpacing = '.06em'; fontWeight = 700; whiteSpace = 'nowrap' }
                    '.bs-scheduling .bs-table td' = @{ paddingTop = '16px'; paddingBottom = '16px' }
                    '.bs-scheduling .bs-table tbody tr:last-child td' = @{ borderBottom = 0 }
                    '.bs-scheduling .bs-empty' = @{ padding = '28px 0' }
                }
                @{
                    '@media (max-width: 800px)' = @{
                        '.grf-hero' = @{ gap = '24px'; padding = '32px' }
                        '.grf-cards' = @{ gridTemplateColumns = '1fr' }
                    }
                }
                @{
                    '@media (max-width: 700px)' = @{
                        '.grf-guide' = @{ padding = '16px 12px 32px' }
                        '.grf-guide-intro' = @{ padding = '24px' }
                        '.grf-guide-grid' = @{ gridTemplateColumns = '1fr' }
                        '.bs-settings' = @{ padding = '16px 12px' }
                        '.bs-settings .bs-settings-grid, .bs-scheduling .bs-fields, .bs-scheduling .bs-stats' = @{ gridTemplateColumns = '1fr' }
                        '.bs-scheduling' = @{ padding = '12px' }
                        '.bs-scheduling .bs-header' = @{ alignItems = 'flex-start'; flexDirection = 'column' }
                        '.bs-scheduling .MuiCard-root > .MuiCardContent-root' = @{ padding = '20px' }
                    }
                }
                @{
                    '@media (max-width: 650px)' = @{
                        '.grf-booking' = @{ padding = '16px 12px 32px' }
                        '.grf-booking-intro' = @{ gridTemplateColumns = '1fr'; gap = '18px'; padding = '24px' }
                        '.grf-booking-brand' = @{ width = '150px' }
                        '.butcher-stepper-card > .MuiCardContent-root' = @{ padding = '20px 16px' }
                        '.grf-booking .grf-animal-fields' = @{ gridTemplateColumns = '1fr'; gap = '18px' }
                        '.grf-booking .MuiStepper-root' = @{ overflowX = 'auto' }
                        '.grf-booking .MuiStepLabel-label' = @{ fontSize = '11px' }
                    }
                }
                @{
                    '@media (max-width: 600px)' = @{
                        '.grf-home' = @{ padding = '16px 12px 32px' }
                        '.grf-hero' = @{ gridTemplateColumns = '1fr'; padding = '28px 24px' }
                        '.grf-hero-logo' = @{ maxWidth = '300px' }
                        '.grf-hero-actions .MuiButton-root' = @{ flex = 1 }
                    }
                }
            )
        }
    }
    light = @{
        palette = @{
            mode = 'light'
            primary = @{ main = '#436b22'; light = '#91c63d'; dark = '#2e4c17'; contrastText = '#ffffff' }
            secondary = @{ main = '#365844'; light = '#64836c'; dark = '#18221a'; contrastText = '#ffffff' }
            background = @{ default = '#f3f6ef'; paper = '#ffffff' }
            text = @{ primary = '#20291d'; secondary = '#53634b' }
            divider = 'rgba(67,107,34,.16)'
        }
        shape = @{ borderRadius = 10 }
    }
    dark = @{
        palette = @{
            mode = 'dark'
            primary = @{ main = '#91c63d'; light = '#b2d978'; dark = '#729e2d'; contrastText = '#16200f' }
            secondary = @{ main = '#a2c5aa'; light = '#c5ddca'; dark = '#6c9476'; contrastText = '#16200f' }
            background = @{ default = '#111813'; paper = '#1c281f' }
            text = @{ primary = '#edf4e8'; secondary = '#b3c3aa' }
            divider = 'rgba(167,214,102,.18)'
        }
        shape = @{ borderRadius = 10 }
    }
}
