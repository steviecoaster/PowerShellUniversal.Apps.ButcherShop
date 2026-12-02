$slotadmin = New-UDPage -Name 'Scheduling Admin' -Url '/slotadmin' -Role @('ButcherShop', 'Administrator') -Content {
    New-UDElement -Tag div -Attributes @{ className = 'bs-scheduling' } -Content {
        New-UDElement -Tag div -Attributes @{ className = 'bs-header' } -Content {
            New-UDElement -Tag div -Content {
                New-UDElement -Tag div -Attributes @{ className = 'bs-eyebrow' } -Content { 'Shop scheduling' }
                New-UDTypography -Variant h4 -Text 'Scheduling workspace' -Style @{ fontWeight = 700; marginBottom = '8px' }
                New-UDElement -Tag div -Attributes @{ className = 'bs-muted' } -Content { 'Plan daily capacity and keep confirmed appointments on track.' }
            }
            New-UDButton -Text 'Open calendar' -Variant outlined -OnClick { Invoke-UDRedirect -Url '/calendar' }
        }
        New-UDGrid -Container -Spacing 3 -Content {
            New-UDGrid -Item -ExtraSmallSize 12 -MediumSize 6 -Content {
                New-UDCard -Content {
                    New-UDElement -Tag div -Attributes @{ className = 'bs-section-heading' } -Content {
                        New-UDTypography -Variant h6 -Text 'Daily capacity' -Style @{ fontWeight = 600; marginBottom = '8px' }
                        New-UDElement -Tag div -Attributes @{ className = 'bs-muted' } -Content { 'Set the number of whole animals per day. One whole equals two halves; confirmed bookings are always protected.' }
                    }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-fields' } -Content {
                        New-UDDatePicker -Id 'capacity-date' -Label 'Date'
                        New-UDSelect -Id 'capacity-shop' -Label 'Shop' -DefaultValue 'Don' -Option {
                            New-UDSelectOption -Name "Don's" -Value Don
                            New-UDSelectOption -Name McConnell -Value McConnell
                        }
                        New-UDSelect -Id 'capacity-species' -Label 'Species' -DefaultValue Beef -Option {
                            New-UDSelectOption -Name Beef -Value Beef
                            New-UDSelectOption -Name Hog -Value Hog
                        }
                        New-UDTextbox -Id 'capacity-total' -Label 'Whole-animal capacity' -Type number -Value 1 -Minimum 0
                    }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-actions' } -Content {
                        New-UDButton -Text 'Set capacity' -Variant contained -OnClick {
                            try {
                                Set-BSSlotCapacity -Date (Get-UDElement -Id 'capacity-date').Value -Shop (Get-UDElement -Id 'capacity-shop').Value -Species (Get-UDElement -Id 'capacity-species').Value -WholeAnimals (Get-UDElement -Id 'capacity-total').Value -ErrorAction Stop
                                Sync-UDElement -Id 'scheduling-admin-data'
                                Show-UDToast -Message 'Capacity saved.'
                            }
                            catch { Show-UDToast -Message $_.Exception.Message -BackgroundColor '#fef3f2' -MessageColor '#b42318' }
                        }
                    }
                }
            }
            New-UDGrid -Item -ExtraSmallSize 12 -MediumSize 6 -Content {
                New-UDCard -Content {
                    New-UDElement -Tag div -Attributes @{ className = 'bs-section-heading' } -Content {
                        New-UDTypography -Variant h6 -Text 'Manage an appointment' -Style @{ fontWeight = 600; marginBottom = '8px' }
                        New-UDElement -Tag div -Attributes @{ className = 'bs-muted' } -Content { 'Use an order number below. Rescheduling checks the destination before releasing the original reservation.' }
                    }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-fields' } -Content {
                        New-UDTextbox -Id 'booking-order-id' -Label 'Order number' -Type number -Minimum 1
                        New-UDSelect -Id 'booking-action' -Label 'Action' -DefaultValue Reschedule -Option {
                            New-UDSelectOption -Name Reschedule -Value Reschedule
                            New-UDSelectOption -Name Cancel -Value Cancel
                        }
                        New-UDDatePicker -Id 'booking-new-date' -Label 'New date (rescheduling)'
                        New-UDSelect -Id 'booking-new-shop' -Label 'New shop (rescheduling)' -DefaultValue Don -Option {
                            New-UDSelectOption -Name "Don's" -Value Don
                            New-UDSelectOption -Name McConnell -Value McConnell
                        }
                    }
                    New-UDElement -Tag div -Attributes @{ className = 'bs-actions' } -Content {
                        New-UDCheckbox -Id 'booking-confirm-change' -Label 'Confirm this booking change'
                        New-UDButton -Text 'Apply booking change' -Variant contained -OnClick {
                            try {
                                if ((Get-UDElement -Id 'booking-confirm-change').Checked -ne $true) { throw 'Confirm the booking change first.' }
                                $parameters = @{
                                    OrderId = (Get-UDElement -Id 'booking-order-id').Value
                                    Action = (Get-UDElement -Id 'booking-action').Value
                                    ErrorAction = 'Stop'
                                }
                                if ($parameters.Action -eq 'Reschedule') {
                                    $parameters.Date = (Get-UDElement -Id 'booking-new-date').Value
                                    $parameters.Shop = (Get-UDElement -Id 'booking-new-shop').Value
                                }
                                Set-BSBooking @parameters
                                Sync-UDElement -Id 'scheduling-admin-data'
                                Show-UDToast -Message 'Booking updated. Refresh the calendar to see the changes.'
                            }
                            catch { Show-UDToast -Message $_.Exception.Message -BackgroundColor '#fef3f2' -MessageColor '#b42318' }
                        }
                    }
                }
            }
        }
        New-UDElement -Tag div -Attributes @{ className = 'bs-data' } -Content {
            New-UDDynamic -Id 'scheduling-admin-data' -Content {
                $capacity = @(Get-BSAvailableSlot -IncludeFull -ErrorAction Stop | Select-Object SlotDate,Shop,Species,TotalSlots,BookingCount,AvailableHalves)
                $bookings = @(Get-BSBookings -ErrorAction Stop)
                $halves = ($capacity | Measure-Object -Property AvailableHalves -Sum).Sum
                New-UDElement -Tag div -Attributes @{ className = 'bs-stats' } -Content {
                    New-UDCard -Content {
                        New-UDElement -Tag div -Attributes @{ className = 'bs-eyebrow' } -Content { 'Scheduled capacity days' }
                        New-UDElement -Tag div -Attributes @{ className = 'bs-stat-value' } -Content { [string]$capacity.Count }
                        New-UDElement -Tag div -Attributes @{ className = 'bs-muted' } -Content { 'Upcoming shop / species dates' }
                    }
                    New-UDCard -Content {
                        New-UDElement -Tag div -Attributes @{ className = 'bs-eyebrow' } -Content { 'Available halves' }
                        New-UDElement -Tag div -Attributes @{ className = 'bs-stat-value' } -Content { [string][int]$halves }
                        New-UDElement -Tag div -Attributes @{ className = 'bs-muted' } -Content { 'Remaining upcoming capacity' }
                    }
                    New-UDCard -Content {
                        New-UDElement -Tag div -Attributes @{ className = 'bs-eyebrow' } -Content { 'Confirmed appointments' }
                        New-UDElement -Tag div -Attributes @{ className = 'bs-stat-value' } -Content { [string]$bookings.Count }
                        New-UDElement -Tag div -Attributes @{ className = 'bs-muted' } -Content { 'All confirmed bookings, including past dates' }
                    }
                }
                New-UDElement -Tag div -Attributes @{ className = 'bs-table' } -Content {
                    New-UDCard -Content {
                        if ($capacity.Count) {
                            New-UDTable -Title 'Capacity and remaining halves' -Data $capacity -Columns @(
                                New-UDTableColumn -Property SlotDate -Title Date
                                New-UDTableColumn -Property Shop -Title Shop
                                New-UDTableColumn -Property Species -Title Species
                                New-UDTableColumn -Property TotalSlots -Title 'Whole-animal capacity'
                                New-UDTableColumn -Property BookingCount -Title Bookings
                                New-UDTableColumn -Property AvailableHalves -Title 'Available halves'
                            )
                        }
                        else {
                            New-UDTypography -Variant h6 -Text 'Capacity and remaining halves' -Style @{ fontWeight = 600 }
                            New-UDElement -Tag div -Attributes @{ className = 'bs-empty' } -Content {
                                New-UDTypography -Variant h6 -Text 'Ready for your next scheduling day'
                                New-UDElement -Tag div -Attributes @{ className = 'bs-muted' } -Content { 'No upcoming capacity is configured. Add a date, shop, and species above to make slots available for booking.' }
                            }
                        }
                    }
                }
                New-UDElement -Tag div -Attributes @{ className = 'bs-table' } -Content {
                    New-UDCard -Content {
                        New-UDTable -Title 'Confirmed bookings' -Data $bookings -Columns @(
                            New-UDTableColumn -Property OrderId -Title Order
                            New-UDTableColumn -Property SlotDate -Title Date
                            New-UDTableColumn -Property SlotShop -Title Shop
                            New-UDTableColumn -Property Species -Title Species
                            New-UDTableColumn -Property Portion -Title Portion
                            New-UDTableColumn -Property FirstName -Title 'First name'
                            New-UDTableColumn -Property LastName -Title 'Last name'
                            New-UDTableColumn -Property CutorderAction -Id 'cutorder-action' -Title Cutorder -OnRender {
                                if ($EventData.SlotShop -in @('McConnell','Don') -and $EventData.Species -in @('Beef','Hog')) {
                                    $cutorderId = [int]$EventData.OrderId
                                    New-UDButton -Id "view-cutorder-$cutorderId" -Text 'View Cutorder' -Variant outlined -Href "/butchershop-cutorder/$cutorderId/print" -Target '_blank'
                                }
                                else {
                                    New-UDTypography -Text 'Cutorder unavailable' -Variant body2
                                }
                            }
                            New-UDTableColumn -Property ConfirmationAction -Id 'confirmation-action' -Title 'Confirmation email' -OnRender {
                                $confirmationOrderId = [int]$EventData.OrderId
                                New-UDButton -Id "resend-confirmation-$confirmationOrderId" -Text 'Resend email' -Variant outlined -ShowLoading -OnClick {
                                    try {
                                        if (-not (@($Roles) -contains 'Administrator' -or @($Roles) -contains 'ButcherShop')) {
                                            throw 'Only scheduling staff can resend confirmation emails.'
                                        }
                                        $sent = Send-BSOrderConfirmation -OrderId $confirmationOrderId -ErrorAction Stop
                                        Show-UDToast -Message "Confirmation for order #$($sent.OrderId) accepted by the email provider for $($sent.Recipient)." -Duration 6000
                                    }
                                    catch {
                                        Write-Error -Message "Confirmation resend failed for order #${confirmationOrderId}: $($_.Exception.Message)" -ErrorAction Continue
                                        Show-UDToast -Message "Email was not confirmed sent: $($_.Exception.Message)" -BackgroundColor '#fef3f2' -MessageColor '#b42318' -Duration 10000
                                    }
                                }
                            }
                        )
                    }
                }
            }
        }
    }
}
