local BeesConfig = {}

--[[
	Every bee, by id (saved in player data; zonesConfig's egg odds use these ids).
	Rarity: Common, Uncommon, Rare, Epic or Legendary (its colour and size odds). Which zone drops it is in
	zonesConfig (each zone's Egg.Odds).
	Each bee has its own egg: named after the bee, coloured by its rarity, and it always hatches into it.
	Name / Rarity: shown in the Bees frame, on its egg and its tools (Rarity colours come from rarityColors).
	Model: the bee's model in ReplicatedStorage.Assets.Bees.
	CashPerSecond: what it earns while it's active on your plot.
	GrowTime: seconds its egg grows on your plot before it can be hatched (keeps growing while you're offline).
	SellValue: cash it sells for at the Sell stand (its egg sells for a share of this, set in sellConfig).
	Incomes grow about 23% from one bee to the next, grow times about 8%; a bee sells for 60 seconds of income.
]]
BeesConfig.Bees = {
	-- Grouped by the zone whose boss drops them (zonesConfig), weakest first; each zone's last bee is its rare chase.
	-- Zone 1 (Meadow, flowers and a pond)
	Bee44 = { Name = "Baby Bee", Rarity = "Common", Model = "Bee44", CashPerSecond = 5, GrowTime = 30, SellValue = 300 },
	Bee1 = { Name = "Ladybug Bee", Rarity = "Common", Model = "Bee1", CashPerSecond = 6, GrowTime = 30, SellValue = 360 },
	Bee4 = { Name = "Dandelion Bee", Rarity = "Common", Model = "Bee4", CashPerSecond = 8, GrowTime = 35, SellValue = 480 },
	Bee3 = { Name = "Froggy Bee", Rarity = "Common", Model = "Bee3", CashPerSecond = 9, GrowTime = 40, SellValue = 540 },
	Bee31 = { Name = "Petal Bee", Rarity = "Uncommon", Model = "Bee31", CashPerSecond = 12, GrowTime = 40, SellValue = 720 },
	-- Zone 2 (Farm, hay and the barn)
	Bee25 = { Name = "Honey Bee", Rarity = "Common", Model = "Bee25", CashPerSecond = 14, GrowTime = 45, SellValue = 840 },
	Bee2 = { Name = "Pumpkin Bee", Rarity = "Common", Model = "Bee2", CashPerSecond = 18, GrowTime = 50, SellValue = 1_080 },
	Bee9 = { Name = "Acorn Bee", Rarity = "Common", Model = "Bee9", CashPerSecond = 22, GrowTime = 50, SellValue = 1_320 },
	Bee46 = { Name = "Scarecrow Bee", Rarity = "Common", Model = "Bee46", CashPerSecond = 27, GrowTime = 55, SellValue = 1_620 },
	Bee47 = { Name = "Farmer Bee", Rarity = "Uncommon", Model = "Bee47", CashPerSecond = 33, GrowTime = 60, SellValue = 1_980 },
	-- Zone 3 (Nuclear Waste Pipe)
	Bee39 = { Name = "Battery Bee", Rarity = "Uncommon", Model = "Bee39", CashPerSecond = 41, GrowTime = 65, SellValue = 2_460 },
	Bee5 = { Name = "Uranium Bee", Rarity = "Uncommon", Model = "Bee5", CashPerSecond = 50, GrowTime = 70, SellValue = 3_000 },
	Bee33 = { Name = "Sludge Bee", Rarity = "Uncommon", Model = "Bee33", CashPerSecond = 62, GrowTime = 80, SellValue = 3_720 },
	Bee49 = { Name = "Mutant Bee", Rarity = "Uncommon", Model = "Bee49", CashPerSecond = 76, GrowTime = 85, SellValue = 4_560 },
	Bee48 = { Name = "Hazmat Bee", Rarity = "Rare", Model = "Bee48", CashPerSecond = 94, GrowTime = 90, SellValue = 5_640 },
	-- Zone 4 (Desert)
	Bee34 = { Name = "Mummy Bee", Rarity = "Uncommon", Model = "Bee34", CashPerSecond = 120, GrowTime = 100, SellValue = 7_200 },
	Bee37 = { Name = "Spider Bee", Rarity = "Uncommon", Model = "Bee37", CashPerSecond = 140, GrowTime = 105, SellValue = 8_400 },
	Bee11 = { Name = "Sand Ninja Bee", Rarity = "Uncommon", Model = "Bee11", CashPerSecond = 180, GrowTime = 115, SellValue = 10_800 },
	Bee50 = { Name = "Cactus Bee", Rarity = "Uncommon", Model = "Bee50", CashPerSecond = 220, GrowTime = 125, SellValue = 13_200 },
	Bee51 = { Name = "Cowboy Bee", Rarity = "Rare", Model = "Bee51", CashPerSecond = 270, GrowTime = 135, SellValue = 16_200 },
	-- Zone 5 (Snow)
	Bee30 = { Name = "Snoozy Bee", Rarity = "Rare", Model = "Bee30", CashPerSecond = 330, GrowTime = 150, SellValue = 19_800 },
	Bee13 = { Name = "Storm Bee", Rarity = "Rare", Model = "Bee13", CashPerSecond = 410, GrowTime = 160, SellValue = 24_600 },
	Bee43 = { Name = "Crystal Bee", Rarity = "Rare", Model = "Bee43", CashPerSecond = 500, GrowTime = 175, SellValue = 30_000 },
	Bee7 = { Name = "Viking Bee", Rarity = "Rare", Model = "Bee7", CashPerSecond = 620, GrowTime = 190, SellValue = 37_200 },
	Bee15 = { Name = "Ice King Bee", Rarity = "Epic", Model = "Bee15", CashPerSecond = 760, GrowTime = 205, SellValue = 45_600 },
	-- Zone 6 (Candy)
	Bee38 = { Name = "Latte Bee", Rarity = "Rare", Model = "Bee38", CashPerSecond = 940, GrowTime = 220, SellValue = 56_400 },
	Bee27 = { Name = "Lovey Bee", Rarity = "Rare", Model = "Bee27", CashPerSecond = 1_200, GrowTime = 240, SellValue = 72_000 },
	Bee29 = { Name = "Lollipop Bee", Rarity = "Rare", Model = "Bee29", CashPerSecond = 1_400, GrowTime = 260, SellValue = 84_000 },
	Bee10 = { Name = "Candy Bee", Rarity = "Rare", Model = "Bee10", CashPerSecond = 1_800, GrowTime = 280, SellValue = 108_000 },
	Bee8 = { Name = "Princess Bee", Rarity = "Epic", Model = "Bee8", CashPerSecond = 2_200, GrowTime = 305, SellValue = 132_000 },
	-- Zone 7 (Lava)
	Bee6 = { Name = "Chef Bee", Rarity = "Epic", Model = "Bee6", CashPerSecond = 2_700, GrowTime = 330, SellValue = 162_000 },
	Bee36 = { Name = "Dragon Knight Bee", Rarity = "Epic", Model = "Bee36", CashPerSecond = 3_300, GrowTime = 355, SellValue = 198_000 },
	Bee52 = { Name = "Fire Bee", Rarity = "Epic", Model = "Bee52", CashPerSecond = 4_100, GrowTime = 385, SellValue = 246_000 },
	Bee53 = { Name = "Firefighter Bee", Rarity = "Epic", Model = "Bee53", CashPerSecond = 5_000, GrowTime = 415, SellValue = 300_000 },
	Bee55 = { Name = "Obsidian Spider Bee", Rarity = "Epic", Model = "Bee55", CashPerSecond = 5_600, GrowTime = 430, SellValue = 336_000 },
	Bee42 = { Name = "Berserker Bee", Rarity = "Legendary", Model = "Bee42", CashPerSecond = 6_200, GrowTime = 450, SellValue = 372_000 },
	-- Zone 8 (Ocean)
	Bee26 = { Name = "Sailor Bee", Rarity = "Epic", Model = "Bee26", CashPerSecond = 7_600, GrowTime = 490, SellValue = 456_000 },
	Bee28 = { Name = "Surfer Bee", Rarity = "Epic", Model = "Bee28", CashPerSecond = 9_400, GrowTime = 530, SellValue = 564_000 },
	Bee54 = { Name = "Jellyfish Bee", Rarity = "Epic", Model = "Bee54", CashPerSecond = 12_000, GrowTime = 575, SellValue = 720_000 },
	Bee45 = { Name = "Scuba Bee", Rarity = "Epic", Model = "Bee45", CashPerSecond = 14_000, GrowTime = 620, SellValue = 840_000 },
	Bee41 = { Name = "Pirate Bee", Rarity = "Legendary", Model = "Bee41", CashPerSecond = 18_000, GrowTime = 670, SellValue = 1_080_000 },
	-- Zone 9 (Space)
	Bee40 = { Name = "Satellite Bee", Rarity = "Legendary", Model = "Bee40", CashPerSecond = 22_000, GrowTime = 730, SellValue = 1_320_000 },
	Bee35 = { Name = "Glitch Bee", Rarity = "Legendary", Model = "Bee35", CashPerSecond = 27_000, GrowTime = 790, SellValue = 1_620_000 },
	Bee32 = { Name = "Moon Bee", Rarity = "Legendary", Model = "Bee32", CashPerSecond = 33_000, GrowTime = 855, SellValue = 1_980_000 },
	Bee12 = { Name = "Rocket Bee", Rarity = "Legendary", Model = "Bee12", CashPerSecond = 41_000, GrowTime = 925, SellValue = 2_460_000 },
	Bee14 = { Name = "Black Hole Bee", Rarity = "Legendary", Model = "Bee14", CashPerSecond = 50_000, GrowTime = 1000, SellValue = 3_000_000 },
}

-- Lowest to highest; the Index lists bees in this order.
BeesConfig.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

-- How active bees fly around your plot.
BeesConfig.Plot = {
	Scale = 0.3, -- the bee models are big; this shrinks them on the plot
	HoverHeight = 3, -- studs above the plot floor they fly at (big ones higher, so they clear it)
	FloorGap = 0.5, -- studs a big bee's underside stays above the floor
	HeightVariation = 1.5, -- each bee flies up to this much higher or lower than that
	Speed = 6, -- studs per second
	TurnSpeed = 4, -- how quickly they turn toward where they're going (higher = snappier)
	PauseTime = { Min = 0.5, Max = 2.5 }, -- seconds they hover in place between flights
	EdgeMargin = 5, -- studs they keep from the plot's fences
	MaxMoveDistance = 300, -- bees further than this from your camera don't move (on your screen)
}

-- Enabled: what bees earn piles up on the plot's CashButton until its owner steps on the button's TouchPart.
-- Disabled (on standby): bees pay straight into their cash, and the CashButton models are put away in
-- ServerStorage.DisabledCashButtons when the server starts (nothing's deleted; set it back to true to use them).
BeesConfig.CashButton = {
	Enabled = true,
	MaxDistance = 80, -- studs away its "$1.2K" label shows
	Cooldown = 0.5, -- seconds between collects (so touching it doesn't collect every frame)
}

BeesConfig.ToolScale = 0.3 -- how small a bee is when it's held as a tool: the same as on the plot (Plot.Scale)
BeesConfig.HoldGap = 0.25 -- studs between your hand and the bottom of a held bee or egg (it sits on your hand)
-- Holding a bee shows a see-through copy of it where it'll go on your plot (where you point, at its size).
BeesConfig.PlacementPreview = { Transparency = 0.5 }

--[[
	Size (saved as each egg's and bee's Weight): every egg rolls its own when the boss drops it, like
	ClimbForAnimals. It keeps it in your inventory and hatches into a bee of the same size. 1 = normal.
	Tiers: a roll picks a tier by its Chance (relative), then a size inside it. Any egg can roll huge.
	BigBoost: later zones' rarities make the tiers above 1x more likely (chance times this), so the first zones'
	eggs are mostly normal and the last zones' turn up big more often.
	DoubleChance: after the roll, each time this comes up (0-1) the size doubles (up to MaxSize).
	Shown: how big it looks (on the ground, on your plot, in your hand) is clamped to MinShown-MaxShown; the
	kg, income and hatch time use the real roll.
	Kg: its rarity's BaseKg times size cubed (a 2x egg weighs 8x).
	Earning: what the size does to its CashPerSecond and SellValue: size^Below up to Cut, flattening to
	size^Above beyond it (2x earns 3.25x, 5x 15.4x, 8x 26.4x).
	HatchTime: bigger eggs take longer to grow: the same up to Flat, then up to Max times as long.
]]
BeesConfig.Size = {
	Tiers = {
		{ Min = 0.85, Max = 1.05, Chance = 2000 }, -- normal
		{ Min = 1.45, Max = 1.55, Chance = 250 }, -- 1.5x
		{ Min = 1.9, Max = 2.1, Chance = 125 }, -- 2x
		{ Min = 2.85, Max = 3.15, Chance = 62.5 }, -- 3x
		{ Min = 3.8, Max = 4.2, Chance = 31.25 }, -- 4x
		{ Min = 0.3, Max = 0.45, Chance = 18 }, -- small
		{ Min = 0.1, Max = 0.2, Chance = 5 }, -- tiny
		{ Min = 5.8, Max = 6.2, Chance = 15.625 }, -- huge
		{ Min = 9.5, Max = 12.5, Chance = 3 }, -- giant
		{ Min = 12, Max = 17, Chance = 0.05 }, -- mega
		{ Min = 20, Max = 35, Chance = 0.0001 }, -- colossal
	},
	BigBoost = { Common = 1, Uncommon = 1.25, Rare = 1.6, Epic = 2.2, Legendary = 3 },
	DoubleChance = 0.01,
	MaxSize = 150,
	MinShown = 0.6,
	MaxShown = 8,
	BaseKg = { Common = 1, Uncommon = 1.5, Rare = 2.5, Epic = 4, Legendary = 6 },
	Earning = { Cut = 5, Below = 1.7, Above = 1.2 },
	HatchTime = { Flat = 2, Mid = 6, MidExponent = 1.389, HighExponent = 0.72, HighMultiplier = 4.6, Max = 20 },
}

-- Public Methods
-- A new size for one of this bee's eggs (two decimals).
function BeesConfig.RollWeight(beeId: string): number
	local settings = BeesConfig.Size
	local bee = BeesConfig.Bees[beeId]
	local boost = bee and settings.BigBoost[bee.Rarity] or 1
	local total = 0
	for _, tier in settings.Tiers do
		total += tier.Chance * (if tier.Min > 1.05 then boost else 1)
	end
	local pick = math.random() * total
	local chosen = settings.Tiers[1]
	for _, tier in settings.Tiers do
		pick -= tier.Chance * (if tier.Min > 1.05 then boost else 1)
		if pick <= 0 then
			chosen = tier
			break
		end
	end
	local size = chosen.Min + math.random() * (chosen.Max - chosen.Min)
	while math.random() < settings.DoubleChance and size * 2 <= settings.MaxSize do
		size *= 2
	end
	return math.round(size * 100) / 100
end

-- How big it looks for its size (the real size clamped to MinShown-MaxShown).
function BeesConfig.ShownScale(weight: number?): number
	return math.clamp(weight or 1, BeesConfig.Size.MinShown, BeesConfig.Size.MaxShown)
end

-- What its size does to its income and sell value (1 for a normal one).
function BeesConfig.ValueMultiplier(weight: number?): number
	local earning = BeesConfig.Size.Earning
	local size = weight or 1
	if size <= 0 then
		return 0
	elseif size <= earning.Cut then
		return size ^ earning.Below
	end
	return (size / earning.Cut) ^ earning.Above * earning.Cut ^ earning.Below
end

-- How many times as long its egg takes to grow (1 up to HatchTime.Flat).
function BeesConfig.HatchMultiplier(weight: number?): number
	local settings = BeesConfig.Size.HatchTime
	local size = weight or 1
	if size <= settings.Flat then
		return 1
	elseif size <= settings.Mid then
		return (size / settings.Flat) ^ settings.MidExponent
	end
	return math.min((size / settings.Mid) ^ settings.HighExponent * settings.HighMultiplier, settings.Max)
end

-- How high above the plot floor this bee model's pivot has to be for all of it to clear the floor (at least
-- its HoverHeight): big ones fly higher.
function BeesConfig.FlyHeight(model: Model, hover: number?): number
	local boxCFrame, boxSize = model:GetBoundingBox()
	local pivotAboveBottom = model:GetPivot().Position.Y - (boxCFrame.Position.Y - boxSize.Y / 2)
	return math.max(hover or BeesConfig.Plot.HoverHeight, pivotAboveBottom + BeesConfig.Plot.FloorGap)
end

-- What this bee earns a second at this size (bees saved before sizes count as 1). Never below $1/s.
function BeesConfig.Income(beeId: string, weight: number?): number
	local bee = BeesConfig.Bees[beeId]
	return if bee then math.max(math.round(bee.CashPerSecond * BeesConfig.ValueMultiplier(weight)), 1) else 0
end

-- "0.003 kg", "0.85 kg", "27.4 kg", "10,925 kg"
function BeesConfig.WeightText(beeId: string, weight: number?): string
	local bee = BeesConfig.Bees[beeId]
	local kg = (bee and BeesConfig.Size.BaseKg[bee.Rarity] or 1) * (weight or 1) ^ 3
	if kg < 0.1 then
		return `{string.format("%.3f", kg)} kg` -- tiny ones would read 0.00
	elseif kg < 10 then
		return `{string.format("%.2f", kg)} kg`
	elseif kg < 100 then
		return `{string.format("%.1f", kg)} kg`
	end
	local whole = tostring(math.round(kg)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return `{whole} kg`
end

return BeesConfig
