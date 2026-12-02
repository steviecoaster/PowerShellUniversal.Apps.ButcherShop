$cutorder = New-UDPage -Name 'Cut Order' -Url '/cutorder/:orderId' -Role @('ButcherShop','Administrator') -Content {
    if (-not (@($Roles) -contains 'ButcherShop' -or @($Roles) -contains 'Administrator')) {
        New-UDTypography -Text 'Please use the private cut-sheet link in your confirmation email.'
        return
    }
    $order = Get-Order -OrderId $orderId
    $Species = $order.Species
    $Shop = $order.SlotShop

    switch ($Species) {
        'Beef' {
            switch ($Shop) {
                'Don' { Show-DonBeefCutOrder -OrderId $orderId }
                'McConnell' { Show-McConnellBeefCutOrder -OrderId $orderId }
            }
        }

        'Hog' {
            switch ($Shop) {
                'Don' { Show-DonHogCutOrder -OrderId $orderId }
                'McConnell' { Show-McConnellHogCutOrder -OrderId $orderId }
            }
        }
    }
}