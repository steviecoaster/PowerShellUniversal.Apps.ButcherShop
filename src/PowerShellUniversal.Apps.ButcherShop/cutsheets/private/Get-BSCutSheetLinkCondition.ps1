function Get-BSCutSheetLinkCondition {
    $table = Invoke-BSSchedulingQuery -Query "SELECT name FROM sqlite_master WHERE type='table' AND name='BSCutSheetLinkBindings';"
    if ($table) { return 'EXISTS (SELECT 1 FROM BSCutSheetLinkBindings b WHERE b.TokenHash=l.TokenHash AND b.Shop=o.SlotShop AND b.Species=o.Species)' }
    # Preserve old McConnell links until trusted link generation upgrades their bindings.
    "o.SlotShop='McConnell'"
}
