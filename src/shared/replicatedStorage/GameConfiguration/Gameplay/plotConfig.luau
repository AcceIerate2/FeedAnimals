local PlotConfig = {}

-- Models in each plot (by name). Hiding happens on each player's screen only.
PlotConfig.NonCollidable = { "CashButton", "PlotUpgradeSign", "HealthUpgradeSign" } -- players walk through them
PlotConfig.OwnedOnly = { "PlotUpgradeSign", "HealthUpgradeSign" } -- hidden on plots nobody has
PlotConfig.OwnerOnly = { "CashButton" } -- only the plot's owner sees it

return PlotConfig
