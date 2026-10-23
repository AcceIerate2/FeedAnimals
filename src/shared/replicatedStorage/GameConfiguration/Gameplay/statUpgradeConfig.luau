local StatUpgradeConfig = {}

--[[
	The stats in the Upgrade panel. Each one is a multiplier that grows by a fixed step every level.
	DataKey: the player data value holding the stat's level (starts at 1).
	MaxLevel: the last level it can reach.
	MultiplierPerLevel: added to the multiplier every level (level 1 = x1).
	BaseCost: cash to go from level 1 to level 2.
	CostGrowth: each upgrade costs this many times the one before.
]]
StatUpgradeConfig.Stats = {
	Damage = {
		DataKey = "DamageLevel",
		MaxLevel = 50,
		MultiplierPerLevel = 0.1,
		BaseCost = 1_000,
		CostGrowth = 1.6,
	},
	Speed = {
		DataKey = "SpeedLevel",
		MaxLevel = 25,
		MultiplierPerLevel = 0.04,
		BaseCost = 2_500,
		CostGrowth = 1.7,
	},
}

-- Public Methods
function StatUpgradeConfig.GetMultiplier(statName: string, level: number): number
	local stat = StatUpgradeConfig.Stats[statName]
	return 1 + (math.clamp(level, 1, stat.MaxLevel) - 1) * stat.MultiplierPerLevel
end

-- x1, x1.1, x1.25
function StatUpgradeConfig.FormatMultiplier(multiplier: number): string
	return "x" .. string.format("%.2f", multiplier):gsub("%.?0+$", "")
end

-- Cash to upgrade from this level to the next.
function StatUpgradeConfig.GetCost(statName: string, level: number): number
	local stat = StatUpgradeConfig.Stats[statName]
	return math.floor(stat.BaseCost * stat.CostGrowth ^ (level - 1))
end

return StatUpgradeConfig
