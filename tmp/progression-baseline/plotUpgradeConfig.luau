local PlotUpgradeConfig = {}

--[[
	One entry per plot level, in order. Level 1 is what every player starts with.
	MaxAnimals: how many animals the player can keep on their plot at this level.
	Cost: cash to upgrade TO this level (level 1 is free).
	ProductId: Developer Product that buys the upgrade TO this level with Robux.
	0 = not set up yet: the sign shows DisplayPrice and the Robux button says "coming soon".
	DisplayPrice: Robux price shown on the sign until ProductId is set up.

	Progression: +2 animals every level; each one costs about what a player earns in the zone they reach it in
	(10x the one before early on, flattening to ~4x late, so the last ones don't stall), between that zone's weapons.
]]
PlotUpgradeConfig.Levels = {
	{ MaxAnimals = 8, Cost = 0, ProductId = 0, DisplayPrice = 0 },
	{ MaxAnimals = 10, Cost = 15_000, ProductId = 0, DisplayPrice = 49 },
	{ MaxAnimals = 12, Cost = 150_000, ProductId = 0, DisplayPrice = 99 },
	{ MaxAnimals = 14, Cost = 1_400_000, ProductId = 0, DisplayPrice = 149 },
	{ MaxAnimals = 16, Cost = 8_500_000, ProductId = 0, DisplayPrice = 249 },
	{ MaxAnimals = 18, Cost = 35_000_000, ProductId = 0, DisplayPrice = 349 },
	{ MaxAnimals = 20, Cost = 150_000_000, ProductId = 0, DisplayPrice = 499 },
	{ MaxAnimals = 22, Cost = 580_000_000, ProductId = 0, DisplayPrice = 699 },
}

PlotUpgradeConfig.MaxLevel = #PlotUpgradeConfig.Levels

-- Public Methods
function PlotUpgradeConfig.GetLevel(level: number)
	return PlotUpgradeConfig.Levels[math.clamp(level, 1, PlotUpgradeConfig.MaxLevel)]
end

return PlotUpgradeConfig
