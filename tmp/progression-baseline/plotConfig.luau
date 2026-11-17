local PlotConfig = {}

-- Models in each plot (by name). Hiding happens on each player's screen only.
PlotConfig.NonCollidable = { "CashButton", "PlotUpgradeSign", "TreeUpgradeSign" } -- players walk through them
PlotConfig.OwnedOnly = { "PlotUpgradeSign", "TreeUpgradeSign" } -- hidden on plots nobody has
PlotConfig.OwnerOnly = { "CashButton" } -- only the plot's owner sees it

return PlotConfig
