$book = New-UDPage -Name 'Book Slot' -Url '/book' -Content {
    $Session:StepperFinished = $false
    $Session:BookingRequestId = [guid]::NewGuid()

    New-UDElement -Tag div -Attributes @{ className = 'grf-booking' } -Content {
        New-UDElement -Tag div -Attributes @{ className = 'grf-booking-intro' } -Content {
            New-UDElement -Tag img -Attributes @{ src = '/butchershop/images/GRF-CustomMeats-Dark.svg'; alt = 'Gundy Ridge Farms Custom Meats'; className = 'grf-booking-brand'; width = 2000; height = 1000 }
            New-UDElement -Tag div -Content {
                New-UDTypography -Variant h4 -Text 'Book your processing date' -Style @{
                    fontWeight   = 600
                    marginBottom = '12px'
                }

                New-UDTypography -Variant body1 -Text 'Use this form to schedule an appointment, select the type of animal, and choose an available processing date.' -Style @{
                    opacity    = 0.85
                    lineHeight = '1.7'
                }

                New-UDTypography -Variant caption -Text 'This usually takes just a couple of minutes.' -Style @{
                    marginTop = '10px'
                    opacity   = 0.7
                }

            }
        }
        New-UDElement -Tag 'div' -Id 'stepper-wrapper' -ClassName 'butcher-stepper-wrapper' -Content {

            # Define card params explicitly here so it's obvious where they come from.
                    

            New-UDDynamic -Id 'stepperdynamic' -Content {
                $cardParams = @{
                    ClassName = 'butcher-stepper-card psu-stepper-card'
                    Content   = {
                        if ($Session:StepperFinished) {
                            New-UDCard -Style @{ padding = '14px'; borderRadius = '10px' } -Content {
                                New-UDGrid -Container -Spacing 2 -Content {
                                    New-UDGrid -Item -SmallSize 12 -Content {
                                        New-UDTypography -Variant h4 -Text 'Thank you!' -Style @{ fontWeight = 700 }
                                    }
                                    New-UDGrid -Item -SmallSize 12 -Content {
                                        New-UDAlert -Severity success -Text "Booking #$($Session:ConfirmedBooking.OrderId) confirmed for $($Session:ConfirmedBooking.SlotDate)."
                                    }
                                }
                            }
                        }
                        else {
                            New-UDStepper -Steps {

                                # Step 1 - Customer Info
                                New-UDStep -Id 'customer' -Label 'Customer Information' -OnLoad {
                                    New-UDGrid -Container -Spacing 2 -Content {

                                        New-UDGrid -Item -ExtraSmallSize 12 -SmallSize 6 -Content {
                                            $firstNameParams = @{
                                                Id          = 'firstName'
                                                Label       = 'First name'
                                                Type        = 'text'
                                                Placeholder = 'Jane'
                                            }
                                            New-UDTextbox @firstNameParams
                                        }

                                        New-UDGrid -Item -ExtraSmallSize 12 -SmallSize 6 -Content {
                                            $lastNameParams = @{
                                                Id          = 'lastName'
                                                Label       = 'Last name'
                                                Type        = 'text'
                                                Placeholder = 'Doe'
                                            }
                                            New-UDTextbox @lastNameParams
                                        }

                                        New-UDGrid -Item -ExtraSmallSize 12 -SmallSize 6 -Content {
                                            $phoneParams = @{
                                                Id          = 'phone'
                                                Label       = 'Phone'
                                                Type        = 'text'
                                                Placeholder = '555-1234'
                                            }
                                            New-UDTextbox @phoneParams
                                        }

                                        New-UDGrid -Item -ExtraSmallSize 12 -SmallSize 6 -Content {
                                            $emailParams = @{
                                                Id          = 'email'
                                                Label       = 'Email'
                                                Type        = 'email'
                                                Placeholder = 'jane@example.local'
                                            }
                                            New-UDTextbox @emailParams
                                        }

                                        New-UDGrid -Item -ExtraSmallSize 12 -Content {
                                            $notesParams = @{
                                                Id        = 'notes'
                                                Label     = 'Notes'
                                                Multiline = $true
                                                Rows      = 4
                                                RowsMax   = 10
                                            }
                                            New-UDTextbox @notesParams
                                        }
                                    }
                                }

                                # Step 2 - Animal
                                New-UDStep -Id 'animal-step' -Label 'Animal Type' -OnLoad {

                                    New-UDElement -Tag div -Attributes @{ className = 'grf-step-note' } -Content {

                                        New-UDTypography -Variant subtitle1 -Text 'Choose your animal and butcher' -Style @{
                                            fontWeight    = 600
                                            marginBottom  = '2px'
                                            letterSpacing = '0.2px'
                                        }

                                        New-UDTypography -Variant body2 -Text 'Select beef or hog, your preferred shop, and a whole or half animal. We will show processing dates with enough capacity for your booking.' -Style @{
                                            opacity    = 0.85
                                            lineHeight = '1.6'
                                        }

                                    }

                                    New-UDElement -Tag div -Attributes @{ className = 'grf-animal-fields' } -Content {
                                        # Animal selector
                                        $animalParams = @{
                                            Id           = 'animal'
                                            Label        = 'Animal'
                                            Option       = {
                                                New-UDSelectOption -Name 'Beef' -Value 'Beef'
                                                New-UDSelectOption -Name 'Hog'  -Value 'Hog'
                                            }
                                            DefaultValue = 'Beef'
                                        }

                                        New-UDSelect @animalParams

                                        # Shop selector (Don / McConnell)
                                        $shopParams = @{ 
                                            Id           = 'shop'
                                            Label        = 'Shop'
                                            Option       = {
                                                New-UDSelectOption -Name "Don's Custom Meats" -Value 'Don'
                                                New-UDSelectOption -Name "McConnell's Farm Market" -Value 'McConnell'
                                            }
                                            DefaultValue = 'Don'
                                        }

                                        New-UDSelect @shopParams

                                        # Portion selector (Whole / Half)
                                        $portionParams = @{
                                            Id           = 'portion'
                                            Label        = 'Portion'
                                            Option       = {
                                                New-UDSelectOption -Name 'Whole' -Value 'Whole'
                                                New-UDSelectOption -Name 'Half'  -Value 'Half'
                                            }
                                            DefaultValue = 'Whole'
                                        }

                                        New-UDSelect @portionParams
                                    }
                                    
                                }

                                # Step 3 - Slot
                                New-UDStep -Id 'slots' -Label 'Choose Date' -OnLoad {

                                    New-UDElement -Tag div -Attributes @{ className = 'grf-step-note' } -Content {

                                        New-UDTypography -Variant subtitle1 -Text 'Select an Available Butcher Slot' -Style @{
                                            fontWeight    = 600
                                            marginBottom  = '2px'
                                            letterSpacing = '0.2px'
                                        }

                                        New-UDTypography -Variant caption -Text 'Pick a date with available capacity for this animal. Only dates with open slots are shown.' -Style @{
                                            opacity    = 0.85
                                            lineHeight = '1.6'
                                        }
                                    }

                                    $slotParams = @{
                                        Id     = 'chosen-slot'
                                        Label  = 'Slot'
                                        Option = {
                                            $year = (Get-Date).Year

                                            # Determine selected type and portion from stepper elements or EventData
                                            $type = $null
                                            if ($EventData -and $EventData.Context -and $EventData.Context.animal) {
                                                $type = $EventData.Context.animal
                                            }
                                            if ([string]::IsNullOrWhiteSpace($type)) {
                                                try { $type = (Get-UDElement -Id 'animal').value } catch { $type = '' }
                                            }

                                            $portion = $null
                                            try { $portion = (Get-UDElement -Id 'portion').value } catch { $portion = $null }
                                            if (-not $portion) { $portion = $EventData.Context.portion }

                                            # Determine selected shop. Prefer EventData (if navigating with context), then UI element, then default.
                                            $shop = $null
                                            if ($EventData -and $EventData.Context -and $EventData.Context.shop) {
                                                $shop = $EventData.Context.shop
                                            }
                                            if (-not $shop) {
                                                try { $shop = (Get-UDElement -Id 'shop').value } catch { }
                                            }
                                            # Normalize common names/aliases to the canonical codes used by DailySlots/Get-AvailableSlot
                                            if ($shop) {
                                                if ($shop -match '(?i)^don') { $shop = 'Don' }
                                                elseif ($shop -match '(?i)^mcconnell') { $shop = 'McConnell' }
                                            }
                                            if (-not $shop) { $shop = 'Don' }

                                            # Map portion to required units
                                            switch ($portion) {
                                                'Whole' { $req = 4 }
                                                'Half' { $req = 2 }
                                                default { throw 'Select a valid portion before choosing a slot.' }
                                            }

                                            # Query available slots for the year and type; then filter by portion units when applicable
                                            # Ask for only available slots for the selected shop/type (year range)
                                            $available = Get-BSAvailableSlot -Species $type -Shop $shop -Portion $portion

                                            # Ensure we always have an array for safe Count checks
                                            $portionUnits = @($available | Where-Object {
                                                    [int]$_.AvailableUnits -ge $req
                                                })

                                            # Sort by SlotDate ascending
                                            $portionUnits = $portionUnits | Sort-Object { [datetime]::Parse($_.SlotDate) }

                                            if ($portionUnits.Count -gt 0) {
                                                $portionUnits | ForEach-Object {
                                                    $label = '{0} - {1} halves available' -f (Get-Date $_.SlotDate).ToLongDateString(), $_.AvailableHalves
                                                    New-UDSelectOption -Name $label -Value $_.SlotDate
                                                }
                                            }
                                            else {
                                                # Explicit empty option to indicate no available slots for the chosen shop/type
                                                New-UDSelectOption -Name 'No slots available!' -Value ''
                                            }                                                    
                                                    
                                        }
                                    }

                                    New-UDSelect @slotParams
                                }

                                # Step 4 - Place Order (review)
                                New-UDStep -Id 'place-order' -Label 'Place Order' -OnLoad {
                                    # Render a review card directly from the stepper's EventData.Context
                                    New-UDElement -Tag 'div' -Content {
                                        # Safely read context values (may be null if user navigated here directly)
                                        $ctx = $EventData.Context
                                        if (-not $ctx) {
                                            New-UDCard -Content {
                                                New-UDTypography -Variant h6 -Text 'No booking data available'
                                                New-UDTypography -Text 'Please complete the previous steps to review your booking.' -Style @{ opacity = 0.8 }
                                            }
                                            return
                                        }

                                        $first = $ctx.firstName
                                        $last = $ctx.lastName
                                        $phone = $ctx.phone
                                        $email = $ctx.email
                                        $notes = $ctx.notes
                                        $animal = $ctx.animal
                                        $portion = $ctx.portion
                                        $shop = $ctx.shop
                                        $slotVal = $ctx.'chosen-slot'

                                        # Normalize slot display
                                        $slotText = if ($slotVal -and ($slotVal -is [string])) {
                                            try { ([DateTime]::Parse($slotVal)).ToShortDateString() } catch { $slotVal }
                                        }
                                        else { $slotVal }

                                        New-UDCard -Style @{ padding = '18px'; borderRadius = '10px' } -Content {
                                            New-UDGrid -Container -Spacing 2 -Content {
                                                New-UDGrid -Item -SmallSize 12 -Content {
                                                    New-UDTypography -Variant h5 -Text 'Review your booking' -Style @{ marginBottom = '6px'; fontWeight = 700 }
                                                    New-UDTypography -Variant caption -Text 'Please confirm the details below before finishing.' -Style @{ opacity = 0.7 }
                                                }

                                                # Two-column summary
                                                New-UDGrid -Container -Spacing 2 -Content {
                                                    New-UDGrid -Item -ExtraSmallSize 12 -SmallSize 6 -Content {
                                                        New-UDTypography -Variant subtitle2 -Text 'Customer' -Style @{ fontWeight = 700; marginBottom = '6px' }
                                                        New-UDTypography -Text ("{0} {1}" -f $first, $last) -Style @{ marginBottom = '6px' }
                                                        New-UDElement -Tag 'br'
                                                        if ($phone) {
                                                            New-UDTypography -Text ("Phone: {0}" -f $phone) -Style @{ opacity = .8; marginBottom = '4px' } 
                                                        }

                                                        if ($email) { 
                                                            New-UDElement -Tag 'br'
                                                            New-UDTypography -Text ("Email: {0}" -f $email) -Style @{ opacity = .8; marginBottom = '4px' } 
                                                            
                                                        }
                                                    }

                                                    New-UDGrid -Item -ExtraSmallSize 12 -SmallSize 6 -Content {
                                                        New-UDTypography -Variant subtitle2 -Text 'Order' -Style @{ fontWeight = 700; marginBottom = '6px' }
                                                        New-UDTypography -Text ("{0} — {1}" -f ($animal ?? '-'), ($portion ?? '-')) -Style @{ marginBottom = '6px' }
                                                        if ($slotText) { 
                                                            New-UDElement -Tag 'br'
                                                            New-UDTypography -Text ("Selected slot: {0}" -f $slotText) -Style @{ opacity = .8; marginBottom = '4px' } 
                                                        }

                                                        if ($shop) { 
                                                            New-UDElement -Tag 'br'
                                                            New-UDTypography -Text ("Shop: {0}" -f $shop) -Style @{ opacity = .8; marginBottom = '4px' } 
                                                        }
                                                    }
                                                }

                                                if ($notes) {
                                                    New-UDGrid -Item -SmallSize 12 -Content {
                                                        New-UDTypography -Variant subtitle2 -Text 'Notes' -Style @{ fontWeight = 700; marginTop = '10px'; marginBottom = '6px' }
                                                        New-UDTypography -Text $notes -Style @{ opacity = .8 }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                            } -OnFinish {
                                if ($Session:StepperFinished) { return }
                                # Validate chosen slot is set and is not an empty placeholder
                                $chosenSlot = $EventData.Context.'chosen-slot'
                                if (-not $chosenSlot) {
                                    Show-UDToast -Message 'Please select a valid slot before finishing.' -BackgroundColor '#fef3f2' -MessageColor '#b42318' -Duration 4000
                                    return
                                }

                                try {
                                    $context = $EventData.Context
                                    $Session:ConfirmedBooking = New-BSBooking -FirstName $context.firstName -LastName $context.lastName -Phone $context.phone -Email $context.email -Notes $context.notes -Shop $context.shop -Species $context.animal -Portion $context.portion -Date $chosenSlot -RequestId $Session:BookingRequestId -ErrorAction Stop
                                    $Session:StepperFinished = $true
                                    Sync-UDElement -Id 'stepperdynamic'
                                }
                                catch {
                                    Write-Error -Message "Booking was not confirmed: $($_.Exception.Message)" -ErrorAction Continue
                                    Show-UDToast -Message "Booking was not confirmed: $($_.Exception.Message)" -BackgroundColor '#fef3f2' -MessageColor '#b42318' -Duration 6000
                                    return
                                }
                                try {
                                    $null = Send-BSOrderConfirmation -OrderId $Session:ConfirmedBooking.OrderId -ErrorAction Stop
                                }
                                catch {
                                    Write-Error -Message "Confirmation email failed for order #$($Session:ConfirmedBooking.OrderId): $($_.Exception.Message)" -ErrorAction Continue
                                    Show-UDToast -Message "Booking is confirmed, but the confirmation email could not be sent: $($_.Exception.Message)" -BackgroundColor '#fef3f2' -MessageColor '#b42318' -Duration 6000
                                }
                            }
                        }
                            
                    }
                }

                New-UDCard @cardParams

            }
        }
    }
}
