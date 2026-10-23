local PlotUpgradeConfig = {}

--[[
	One entry per plot level, in order. Level 1 is what every player starts with.
	MaxBees: how many bees the player can keep on their plot at this level.
	Cost: cash to upgrade TO this level (level 1 is free).
	ProductId: Developer Product that buys the upgrade TO this level with Robux.
	0 = not set up yet: the sign shows DisplayPrice and the Robux button says "coming soon".
	DisplayPrice: Robux price shown on the sign until ProductId is set up.

	Progression: +2 bees every level, and each upgrade costs roughly 16x the one before.
]]
PlotUpgradeConfig.Levels = {
	{ MaxBees = 8, Cost = 0, ProductId = 0, DisplayPrice = 0 },
	{ MaxBees = 10, Cost = 25_000, ProductId = 0, DisplayPrice = 49 },
	{ MaxBees = 12, Cost = 400_000, ProductId = 0, DisplayPrice = 99 },
	{ MaxBees = 14, Cost = 6_500_000, ProductId = 0, DisplayPrice = 149 },
	{ MaxBees = 16, Cost = 100_000_000, ProductId = 0, DisplayPrice = 249 },
	{ MaxBees = 18, Cost = 1_600_000_000, ProductId = 0, DisplayPrice = 349 },
	{ MaxBees = 20, Cost = 25_000_000_000, ProductId = 0, DisplayPrice = 499 },
	{ MaxBees = 22, Cost = 400_000_000_000, ProductId = 0, DisplayPrice = 699 },
}

PlotUpgradeConfig.MaxLevel = #PlotUpgradeConfig.Levels

-- Public Methods
function PlotUpgradeConfig.GetLevel(level: number)
	return PlotUpgradeConfig.Levels[math.clamp(level, 1, PlotUpgradeConfig.MaxLevel)]
end

return PlotUpgradeConfig
