local PlotUpgradeConfig = {}

--[[
	One entry per plot level, in order. Level 1 is what every player starts with.
	MaxAnimals: how many animals the player can keep on their plot at this level.
	Cost: cash to upgrade TO this level (level 1 is free).
	ProductId: Developer Product that buys the upgrade TO this level with Robux.
	0 = not set up yet: the sign shows DisplayPrice and the Robux button says "coming soon".
	DisplayPrice: Robux price shown on the sign until ProductId is set up.
	Fence: the look of the plot's fence at this level (a style in fenceStylesConfig; "Default": as built in Studio).

	Progression: +2 animals every level, with expansion purchases between weapons. The final expansion is
	a collection goal after the final-zone weapon, rather than a prerequisite for reaching that zone.
]]
PlotUpgradeConfig.Levels = {
	{ MaxAnimals = 8, Cost = 0, ProductId = 0, DisplayPrice = 0, Fence = "Default" },
	{ MaxAnimals = 10, Cost = 1_000, ProductId = 3734584320, DisplayPrice = 49, Fence = "Picket" },
	{ MaxAnimals = 12, Cost = 1_000_000, ProductId = 3734584350, DisplayPrice = 99, Fence = "Bamboo" },
	{ MaxAnimals = 14, Cost = 150_000_000, ProductId = 3734584379, DisplayPrice = 149, Fence = "Palisade" },
	{ MaxAnimals = 16, Cost = 2_000_000_000, ProductId = 3734584769, DisplayPrice = 249, Fence = "StoneWall" },
	{ MaxAnimals = 18, Cost = 30_000_000_000, ProductId = 3734584442, DisplayPrice = 349, Fence = "Hedge" },
	{ MaxAnimals = 20, Cost = 3_500_000_000_000, ProductId = 3734584471, DisplayPrice = 499, Fence = "Trellis" },
	{ MaxAnimals = 22, Cost = 70_000_000_000_000, ProductId = 3734584502, DisplayPrice = 699, Fence = "StoneLog" },
}

PlotUpgradeConfig.MaxLevel = #PlotUpgradeConfig.Levels

-- Public Methods
function PlotUpgradeConfig.GetLevel(level: number)
	return PlotUpgradeConfig.Levels[math.clamp(level, 1, PlotUpgradeConfig.MaxLevel)]
end

return PlotUpgradeConfig
