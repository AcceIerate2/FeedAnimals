-- Config
local zonesConfig = require(script.Parent.zonesConfig)

local StatUpgradeConfig = {}

-- The most eggs any boss drops (zonesConfig Egg.Amount): Max Carry tops out there.
local mostEggs = 1
for _, zone in zonesConfig.Zones do
	mostEggs = math.max(mostEggs, zone.Egg.Amount or 1)
end

--[[
	The stats in the Upgrade panel (each has a row there, named after it, in StarterGui.Panels.Upgrade.Content).
	DataKey: the player data value holding the stat's level (starts at 1).
	MaxLevel: the last level it can reach.
	BaseCost: cash to go from level 1 to level 2.
	CostGrowth: each upgrade costs this many times the one before.
	Kind:
		"Multiplier" (Damage, Speed): x1 at level 1, MultiplierPerLevel more every level.
		"Health": their max health, BaseHealth at level 1 and HealthPerLevel more every level. They can only buy
			as many levels as their Max Health allows (CappedBy).
		"HealthCap" (Max Health): how far Health can go: LevelsPerLevel more Health levels every level. Shown as
			the max health that allows.
		"Carry" (Max Carry): how many boss eggs they can carry at once (carryConfig): BaseCarry at level 1 and
			CarryPerLevel more every level. Its MaxLevel is however many eggs a boss drops, so maxed = grab them all.
]]
StatUpgradeConfig.Stats = {
-- Benefits and saved level caps stay stable. Costs are balanced against the weapon and plot ladders.
	Damage = {
		Kind = "Multiplier",
		DataKey = "DamageLevel",
		MaxLevel = 50,
		MultiplierPerLevel = 0.1,
		BaseCost = 1_250,
		CostGrowth = 1.25,
	},
	Speed = {
		Kind = "Multiplier",
		DataKey = "SpeedLevel",
		MaxLevel = 25,
		MultiplierPerLevel = 0.06,
		BaseCost = 800,
		CostGrowth = 1.55,
	},
	Health = {
		Kind = "Health",
		DisplayName = "Health",
		DataKey = "HealthLevel",
		MaxLevel = 41,
		BaseHealth = 100,
		HealthPerLevel = 50,
		CappedBy = "MaxHealth",
		BaseCost = 450,
		CostGrowth = 1.3,
	},
	MaxHealth = {
		Kind = "HealthCap",
		DisplayName = "Max Health",
		DataKey = "MaxHealthLevel",
		MaxLevel = 20,
		LevelsPerLevel = 2,
		Caps = "Health",
		BaseCost = 5_000,
		CostGrowth = 1.65,
	},
	MaxCarry = {
		Kind = "Carry",
		DisplayName = "Max Carry",
		DataKey = "MaxCarryLevel",
		BaseCarry = 1,
		CarryPerLevel = 1,
		MaxLevel = mostEggs, -- 1 egg at level 1 ... every egg a boss drops at the top
		BaseCost = 15_000, -- first-session choice alongside the first plot expansion
		CostGrowth = 8, -- $15K, $120K, $960K, $7.68M: extra eggs arrive across several zones
	},
}

-- Public Methods
function StatUpgradeConfig.GetMultiplier(statName: string, level: number): number
	local stat = StatUpgradeConfig.Stats[statName]
	return 1 + (math.clamp(level, 1, stat.MaxLevel) - 1) * (stat.MultiplierPerLevel or 0)
end

-- x1, x1.1, x1.25
function StatUpgradeConfig.FormatMultiplier(multiplier: number): string
	return "x" .. string.format("%.2f", multiplier):gsub("%.?0+$", "")
end

-- Max health at this Health level.
function StatUpgradeConfig.GetHealth(level: number): number
	local stat = StatUpgradeConfig.Stats.Health
	return stat.BaseHealth + (math.clamp(level, 1, stat.MaxLevel) - 1) * stat.HealthPerLevel
end

-- How many boss eggs they can carry at this Max Carry level.
function StatUpgradeConfig.GetCarry(level: number): number
	local stat = StatUpgradeConfig.Stats.MaxCarry
	return stat.BaseCarry + (math.clamp(level, 1, stat.MaxLevel) - 1) * stat.CarryPerLevel
end

-- The highest Health level this Max Health level lets them buy.
function StatUpgradeConfig.GetHealthCap(maxHealthLevel: number): number
	local stat = StatUpgradeConfig.Stats.MaxHealth
	local level = math.clamp(maxHealthLevel, 1, stat.MaxLevel)
	return math.min(1 + level * stat.LevelsPerLevel, StatUpgradeConfig.Stats.Health.MaxLevel)
end

-- What a stat is at a level, as shown in its row ("x1.2", "240", "300").
function StatUpgradeConfig.FormatValue(statName: string, level: number): string
	local stat = StatUpgradeConfig.Stats[statName]
	if stat.Kind == "Health" then
		return tostring(StatUpgradeConfig.GetHealth(level))
	elseif stat.Kind == "HealthCap" then
		return tostring(StatUpgradeConfig.GetHealth(StatUpgradeConfig.GetHealthCap(level)))
	elseif stat.Kind == "Carry" then
		local carry = StatUpgradeConfig.GetCarry(level)
		return `{carry} {if carry == 1 then "Egg" else "Eggs"}`
	end
	return StatUpgradeConfig.FormatMultiplier(StatUpgradeConfig.GetMultiplier(statName, level))
end

-- The highest level they can buy right now: its MaxLevel, or for Health, what their Max Health allows.
-- levelOf(statName) gives their level of a stat.
function StatUpgradeConfig.GetLevelLimit(statName: string, levelOf: (string) -> number): number
	local stat = StatUpgradeConfig.Stats[statName]
	if stat.CappedBy then
		return math.min(stat.MaxLevel, StatUpgradeConfig.GetHealthCap(levelOf(stat.CappedBy)))
	end
	return stat.MaxLevel
end

-- Cash to upgrade from this level to the next.
function StatUpgradeConfig.GetCost(statName: string, level: number): number
	local stat = StatUpgradeConfig.Stats[statName]
	return math.floor(stat.BaseCost * stat.CostGrowth ^ (level - 1))
end

return StatUpgradeConfig
