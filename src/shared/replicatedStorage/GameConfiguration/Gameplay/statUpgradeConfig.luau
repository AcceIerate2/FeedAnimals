local StatUpgradeConfig = {}

--[[
	The stats in the Upgrade panel (each has a row there, named after it, in StarterGui.Panels.Upgrade.Content).
	DataKey: the player data value holding the stat's level (starts at 1).
	MaxLevel: the last level it can reach.
	BaseCost: cash to go from level 1 to level 2.
	CostGrowth: each upgrade costs this many times the one before.
	Costs (instead of BaseCost/CostGrowth): a list, Costs[n] = cash to go from level n to n + 1.
	Kind:
		"Multiplier" (Damage): x1 at level 1, MultiplierPerLevel more every level.
		"WalkSpeed" (Speed): their walk speed, BaseSpeed at level 1 and SpeedPerLevel more every level.
		"Health": their max health, BaseHealth at level 1 and HealthPerLevel more every level. They can only buy
			as many levels as their Health Limit allows (CappedBy).
		"HealthCap" (Health Limit): how far Health can go: LevelsPerLevel more Health levels every level. Shown as
			the max health that allows.
	Robux: the Developer Products that buy one level, by the level bought: the first whose UpTo reaches it. Buttons
		show Roblox's live price. DisplayPrice: what a purchase that can't give a level pays out in cash by.
		ProductId 0 = not set up yet (the button says SOON).
]]
StatUpgradeConfig.Stats = {
-- Benefits and saved level caps stay stable. Costs are on ClimbForAnimals' scale (rescaled zone by zone with animal income).
	Damage = {
		Kind = "Multiplier",
		DataKey = "DamageLevel",
		MaxLevel = 50,
		MultiplierPerLevel = 0.2, -- x1.2 after the first upgrade, x10.8 at level 50 (was 0.1: upgrades felt too small)
		Robux = {
			{ UpTo = 17, ProductId = 3734564521, DisplayPrice = 19 }, -- Damage 1
			{ UpTo = 34, ProductId = 3734564711, DisplayPrice = 49 }, -- Damage 2
			{ UpTo = 50, ProductId = 3734564731, DisplayPrice = 99 }, -- Damage 3
		},
		Costs = {
			5_300, 6_600, 8_200, 10_000, 13_000, 16_000, 20_000, 27_000, 38_000, 53_000,
			74_000, 110_000, 210_000, 400_000, 780_000, 1_500_000, 2_600_000, 4_000_000, 6_100_000, 9_400_000,
			14_000_000, 22_000_000, 33_000_000, 50_000_000, 76_000_000, 140_000_000, 340_000_000, 700_000_000, 1_200_000_000, 2_200_000_000,
			3_300_000_000, 5_600_000_000, 8_100_000_000, 12_000_000_000, 18_000_000_000, 20_000_000_000, 22_000_000_000, 28_000_000_000, 30_000_000_000, 36_000_000_000,
			57_000_000_000, 98_000_000_000, 160_000_000_000, 270_000_000_000, 410_000_000_000, 530_000_000_000, 670_000_000_000, 880_000_000_000, 1_100_000_000_000,
		},
	},
	-- Real walk speed, not a multiplier: 16 (Roblox's normal) at level 1 and +4 every level up to SlowFrom (16, 20,
	-- 24 ... 100 at level 22), then +SlowPerLevel (102, 104 ... 116 at level 30), so each upgrade is a jump you can
	-- feel and the top end doesn't run away. Costs start cheap (5K, 16K, 50K: early wins for new players), then follow the reference game: 90B-120B round level 20, 480B at 25.
	Speed = {
		Kind = "WalkSpeed",
		DataKey = "SpeedLevel",
		MaxLevel = 30,
		BaseSpeed = 16,
		SpeedPerLevel = 4,
		SlowFrom = 22, -- levels after this one add SlowPerLevel instead
		SlowPerLevel = 2,
		Robux = {
			{ UpTo = 11, ProductId = 3734564748, DisplayPrice = 19 }, -- Speed 1
			{ UpTo = 21, ProductId = 3734564767, DisplayPrice = 49 }, -- Speed 2
			{ UpTo = 30, ProductId = 3734564789, DisplayPrice = 99 }, -- Speed 3
		},
		-- Costs[n]: cash to go from level n to n + 1.
		Costs = {
			5_000, 16_000, 50_000, 175_000, 575_000, 1_900_000, 6_000_000, 20_000_000, 65_000_000, 210_000_000,
			690_000_000, 1_500_000_000, 3_500_000_000, 7_900_000_000, 18_000_000_000, 40_000_000_000, 90_000_000_000, 100_000_000_000, 110_000_000_000, 120_000_000_000,
			160_000_000_000, 210_000_000_000, 275_000_000_000, 365_000_000_000, 480_000_000_000, 620_000_000_000, 800_000_000_000, 1_050_000_000_000, 1_350_000_000_000,
		},
	},
	Health = {
		Kind = "Health",
		DisplayName = "Health",
		DataKey = "HealthLevel",
		MaxLevel = 41,
		BaseHealth = 100,
		HealthPerLevel = 75, -- 3,100 at level 41 (was 50: 2,100)
		CappedBy = "MaxHealth",
		Robux = {
			{ UpTo = 14, ProductId = 3734564809, DisplayPrice = 19 }, -- Health 1
			{ UpTo = 28, ProductId = 3734564827, DisplayPrice = 49 }, -- Health 2
			{ UpTo = 41, ProductId = 3734564853, DisplayPrice = 99 }, -- Health 3
		},
		Costs = {
			1_900, 2_500, 3_200, 4_200, 5_400, 7_000, 9_100, 12_000, 15_000, 20_000,
			29_000, 43_000, 63_000, 93_000, 190_000, 420_000, 910_000, 2_000_000, 3_300_000, 5_500_000,
			9_200_000, 15_000_000, 25_000_000, 40_000_000, 66_000_000, 140_000_000, 340_000_000, 790_000_000, 1_500_000_000, 2_800_000_000,
			4_700_000_000, 7_600_000_000, 12_000_000_000, 18_000_000_000, 22_000_000_000, 25_000_000_000, 30_000_000_000, 33_000_000_000, 63_000_000_000, 110_000_000_000,
		},
	},
	MaxHealth = {
		Kind = "HealthCap",
		DisplayName = "Health Limit", -- (not "Max Health": that's what Health packs give)
		DataKey = "MaxHealthLevel",
		MaxLevel = 20,
		LevelsPerLevel = 2,
		Caps = "Health",
		Robux = {
			{ UpTo = 7, ProductId = 3734564875, DisplayPrice = 19 }, -- MaxHealth 1
			{ UpTo = 14, ProductId = 3734564899, DisplayPrice = 49 }, -- MaxHealth 2
			{ UpTo = 20, ProductId = 3734564921, DisplayPrice = 99 }, -- MaxHealth 3
		},
		Costs = {
			21_000, 44_000, 93_000, 390_000, 1_700_000, 4_800_000, 13_000_000, 32_000_000, 81_000_000, 480_000_000,
			1_800_000_000, 5_100_000_000, 12_000_000_000, 22_000_000_000, 28_000_000_000, 53_000_000_000, 170_000_000_000, 450_000_000_000, 800_000_000_000,
		},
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

-- Their walk speed at this Speed level.
function StatUpgradeConfig.GetWalkSpeed(level: number): number
	local stat = StatUpgradeConfig.Stats.Speed
	level = math.clamp(level, 1, stat.MaxLevel)
	local slowFrom = stat.SlowFrom or stat.MaxLevel
	local fast = math.min(level, slowFrom) - 1
	local slow = math.max(level - slowFrom, 0)
	return stat.BaseSpeed + fast * stat.SpeedPerLevel + slow * (stat.SlowPerLevel or stat.SpeedPerLevel)
end

-- The highest Health level this Health Limit level lets them buy.
function StatUpgradeConfig.GetHealthCap(maxHealthLevel: number): number
	local stat = StatUpgradeConfig.Stats.MaxHealth
	local level = math.clamp(maxHealthLevel, 1, stat.MaxLevel)
	return math.min(1 + level * stat.LevelsPerLevel, StatUpgradeConfig.Stats.Health.MaxLevel)
end

-- What a stat is at a level, as shown in its row ("x1.2", "240", "300").
-- bonusHealth: what Health packs added (BonusHealth). Health and its limit include it, to match their health bar.
function StatUpgradeConfig.FormatValue(statName: string, level: number, bonusHealth: number?): string
	local stat = StatUpgradeConfig.Stats[statName]
	if stat.Kind == "Health" or stat.Kind == "HealthCap" then
		local healthLevel = if stat.Kind == "Health" then level else StatUpgradeConfig.GetHealthCap(level)
		local health = tostring(math.floor(StatUpgradeConfig.GetHealth(healthLevel) + (bonusHealth or 0)))
		-- "10,150": in full, as a +50 would vanish in "10.1K"
		return (health:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
	elseif stat.Kind == "WalkSpeed" then
		return tostring(StatUpgradeConfig.GetWalkSpeed(level))
	end
	return StatUpgradeConfig.FormatMultiplier(StatUpgradeConfig.GetMultiplier(statName, level))
end

-- The highest level they can buy right now: its MaxLevel, or for Health, what their Health Limit allows.
-- levelOf(statName) gives their level of a stat.
function StatUpgradeConfig.GetLevelLimit(statName: string, levelOf: (string) -> number): number
	local stat = StatUpgradeConfig.Stats[statName]
	if stat.CappedBy then
		return math.min(stat.MaxLevel, StatUpgradeConfig.GetHealthCap(levelOf(stat.CappedBy)))
	end
	return stat.MaxLevel
end

-- The Robux product that buys this level, and which tier it is.
function StatUpgradeConfig.RobuxFor(statName: string, levelBought: number)
	for tier, product in StatUpgradeConfig.Stats[statName].Robux or {} do
		if levelBought <= product.UpTo then
			return product, tier
		end
	end
	return nil, nil
end

-- Cash to upgrade from this level to the next.
function StatUpgradeConfig.GetCost(statName: string, level: number): number
	local stat = StatUpgradeConfig.Stats[statName]
	if stat.Costs then
		return stat.Costs[math.clamp(level, 1, #stat.Costs)]
	end
	return math.floor(stat.BaseCost * stat.CostGrowth ^ (level - 1))
end

return StatUpgradeConfig
