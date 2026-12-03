-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

local AnimalsConfig = {}

--[[
	Every animal, by id (saved in player data; zonesConfig's egg odds use these ids).
	Rarity: Common, Uncommon, Rare, Epic or Legendary (its colour and size odds). Which zone drops it is in
	zonesConfig (each zone's Egg.Odds).
	Each animal has its own egg (ReplicatedStorage.Assets.Eggs.<Mutation>.<id>Egg), and it always hatches into it.
	Name / Rarity: shown in the Animals frame, on its egg and its tools (Rarity colours come from rarityColors).
	Model: the animal's model in ReplicatedStorage.Assets.Animals.<Mutation> (one folder per mutation, below).
	Size on your plot is its model's own (the models are made to scale with each other), times its rolled size.
	CashPerSecond: what it earns while it's active on your plot.
	GrowTime: seconds its egg grows on your plot before it can be hatched (keeps growing while you're offline).
	SellValue: cash it sells for at the Sell stand (its egg sells for a share of this, set in sellConfig).
	Incomes grow about 19% from one animal to the next; an animal sells for 60 seconds of base income.
	Later zones' first three eggs hatch sooner than their chase animals, so a new zone pays off during the session.
]]
AnimalsConfig.Animals = {
	-- Grouped by the zone whose boss drops them (zonesConfig), weakest first; each zone's last animal is its rare chase.
	-- Zone 1 (Meadow)
	Bunny = { Name = "Bunny", Rarity = "Common", Model = "Bunny", CashPerSecond = 1, GrowTime = 10, SellValue = 60 },
	Hamster = { Name = "Hamster", Rarity = "Common", Model = "Hamster", CashPerSecond = 2, GrowTime = 15, SellValue = 120 },
	GuineaPig = { Name = "Guinea Pig", Rarity = "Common", Model = "GuineaPig", CashPerSecond = 8, GrowTime = 25, SellValue = 480 },
	Frog = { Name = "Frog", Rarity = "Common", Model = "Frog", CashPerSecond = 35, GrowTime = 40, SellValue = 2_100 },
	Quokka = { Name = "Quokka", Rarity = "Common", Model = "Quokka", CashPerSecond = 45, GrowTime = 50, SellValue = 2_700 },
	Snail = { Name = "Snail", Rarity = "Common", Model = "Snail", CashPerSecond = 180, GrowTime = 90, SellValue = 10_800 },
	MuscovyDuck = { Name = "Muscovy Duck", Rarity = "Common", Model = "MuscovyDuck", CashPerSecond = 240, GrowTime = 120, SellValue = 14_400 },
	Turtle = { Name = "Turtle", Rarity = "Uncommon", Model = "Turtle", CashPerSecond = 1_800, GrowTime = 300, SellValue = 108_000 },
	-- Zone 2 (Farm)
	Chicken = { Name = "Chicken", Rarity = "Common", Model = "Chicken", CashPerSecond = 3, GrowTime = 15, SellValue = 180 },
	Cat = { Name = "Cat", Rarity = "Common", Model = "Cat", CashPerSecond = 4, GrowTime = 20, SellValue = 240 },
	GoldenRetriever = { Name = "Golden Retriever", Rarity = "Common", Model = "GoldenRetriever", CashPerSecond = 12, GrowTime = 30, SellValue = 720 },
	Goat = { Name = "Goat", Rarity = "Common", Model = "Goat", CashPerSecond = 60, GrowTime = 50, SellValue = 3_600 },
	Yak = { Name = "Yak", Rarity = "Common", Model = "Yak", CashPerSecond = 260, GrowTime = 90, SellValue = 15_600 },
	Cow = { Name = "Cow", Rarity = "Common", Model = "Cow", CashPerSecond = 320, GrowTime = 120, SellValue = 19_200 },
	AustralianCattleDog = { Name = "Cattle Dog", Rarity = "Common", Model = "AustralianCattleDog", CashPerSecond = 2_800, GrowTime = 300, SellValue = 168_000 },
	Horse = { Name = "Horse", Rarity = "Uncommon", Model = "Horse", CashPerSecond = 220_000, GrowTime = 1500, SellValue = 13_200_000 },
	-- Zone 3 (Nuclear Waste Pipe)
	Pigeon = { Name = "Pigeon", Rarity = "Uncommon", Model = "Pigeon", CashPerSecond = 220, GrowTime = 20, SellValue = 13_200 },
	Bat = { Name = "Bat", Rarity = "Uncommon", Model = "Bat", CashPerSecond = 300, GrowTime = 30, SellValue = 18_000 },
	Lizard = { Name = "Lizard", Rarity = "Uncommon", Model = "Lizard", CashPerSecond = 790, GrowTime = 45, SellValue = 47_400 },
	Snake = { Name = "Snake", Rarity = "Uncommon", Model = "Snake", CashPerSecond = 1_450, GrowTime = 75, SellValue = 87_000 },
	Hyena = { Name = "Hyena", Rarity = "Uncommon", Model = "Hyena", CashPerSecond = 3_600, GrowTime = 150, SellValue = 216_000 },
	Crocodile = { Name = "Crocodile", Rarity = "Uncommon", Model = "Crocodile", CashPerSecond = 16_000, GrowTime = 240, SellValue = 960_000 },
	Bunyip = { Name = "Bunyip", Rarity = "Uncommon", Model = "Bunyip", CashPerSecond = 18_500, GrowTime = 300, SellValue = 1_110_000 },
	TripleCobra = { Name = "Triple Cobra", Rarity = "Rare", Model = "TripleCobra", CashPerSecond = 280_000, GrowTime = 1800, SellValue = 16_800_000 },
	-- Zone 4 (Desert)
	Llama = { Name = "Llama", Rarity = "Uncommon", Model = "Llama", CashPerSecond = 1_000, GrowTime = 30, SellValue = 60_000 },
	Ostrich = { Name = "Ostrich", Rarity = "Uncommon", Model = "Ostrich", CashPerSecond = 4_500, GrowTime = 40, SellValue = 270_000 },
	Kangaroo = { Name = "Kangaroo", Rarity = "Uncommon", Model = "Kangaroo", CashPerSecond = 15_500, GrowTime = 60, SellValue = 930_000 },
	Cobra = { Name = "Cobra", Rarity = "Uncommon", Model = "Cobra", CashPerSecond = 20_000, GrowTime = 120, SellValue = 1_200_000 },
	Jackal = { Name = "Jackal", Rarity = "Uncommon", Model = "Jackal", CashPerSecond = 25_000, GrowTime = 150, SellValue = 1_500_000 },
	Zebra = { Name = "Zebra", Rarity = "Uncommon", Model = "Zebra", CashPerSecond = 35_000, GrowTime = 270, SellValue = 2_100_000 },
	Caracal = { Name = "Caracal", Rarity = "Uncommon", Model = "Caracal", CashPerSecond = 50_000, GrowTime = 360, SellValue = 3_000_000 },
	Lion = { Name = "Lion", Rarity = "Rare", Model = "Lion", CashPerSecond = 3_500_000, GrowTime = 5400, SellValue = 210_000_000 },
	-- Zone 5 (Snow)
	Owl = { Name = "Owl", Rarity = "Rare", Model = "Owl", CashPerSecond = 15_000, GrowTime = 45, SellValue = 900_000 },
	Seal = { Name = "Seal", Rarity = "Rare", Model = "Seal", CashPerSecond = 18_000, GrowTime = 60, SellValue = 1_080_000 },
	Wolf = { Name = "Wolf", Rarity = "Rare", Model = "Wolf", CashPerSecond = 25_000, GrowTime = 120, SellValue = 1_500_000 },
	Bear = { Name = "Bear", Rarity = "Rare", Model = "Bear", CashPerSecond = 35_000, GrowTime = 240, SellValue = 2_100_000 },
	Akita = { Name = "Akita", Rarity = "Rare", Model = "Akita", CashPerSecond = 42_000, GrowTime = 300, SellValue = 2_520_000 },
	PolarBear = { Name = "Polar Bear", Rarity = "Rare", Model = "PolarBear", CashPerSecond = 400_000, GrowTime = 900, SellValue = 24_000_000 },
	Fenrir = { Name = "Fenrir", Rarity = "Rare", Model = "Fenrir", CashPerSecond = 5_000_000, GrowTime = 6300, SellValue = 300_000_000 },
	Mammoth = { Name = "Mammoth", Rarity = "Epic", Model = "Mammoth", CashPerSecond = 65_000_000, GrowTime = 14400, SellValue = 3_900_000_000 },
	-- Zone 6 (Candy)
	Parrot = { Name = "Parrot", Rarity = "Rare", Model = "Parrot", CashPerSecond = 30_000, GrowTime = 60, SellValue = 1_800_000 },
	Koala = { Name = "Koala", Rarity = "Rare", Model = "Koala", CashPerSecond = 45_000, GrowTime = 90, SellValue = 2_700_000 },
	Capybara = { Name = "Capybara", Rarity = "Rare", Model = "Capybara", CashPerSecond = 60_000, GrowTime = 180, SellValue = 3_600_000 },
	Pony = { Name = "Pony", Rarity = "Rare", Model = "Pony", CashPerSecond = 80_000, GrowTime = 240, SellValue = 4_800_000 },
	BichonFrise = { Name = "Bichon Frise", Rarity = "Rare", Model = "BichonFrise", CashPerSecond = 110_000, GrowTime = 420, SellValue = 6_600_000 },
	Kitsune = { Name = "Kitsune", Rarity = "Epic", Model = "Kitsune", CashPerSecond = 8_000_000, GrowTime = 7200, SellValue = 480_000_000 },
	Jackalope = { Name = "Jackalope", Rarity = "Epic", Model = "Jackalope", CashPerSecond = 85_000_000, GrowTime = 16200, SellValue = 5_100_000_000 },
	Unicorn = { Name = "Unicorn", Rarity = "Epic", Model = "Unicorn", CashPerSecond = 100_000_000, GrowTime = 18000, SellValue = 6_000_000_000 },
	-- Zone 7 (Lava)
	Gallimimus = { Name = "Gallimimus", Rarity = "Epic", Model = "Gallimimus", CashPerSecond = 150_000, GrowTime = 75, SellValue = 9_000_000 },
	Velociraptor = { Name = "Velociraptor", Rarity = "Epic", Model = "Velociraptor", CashPerSecond = 225_000, GrowTime = 120, SellValue = 13_500_000 },
	Ankylosaurus = { Name = "Ankylosaurus", Rarity = "Epic", Model = "Ankylosaurus", CashPerSecond = 300_000, GrowTime = 240, SellValue = 18_000_000 },
	Triceratops = { Name = "Triceratops", Rarity = "Epic", Model = "Triceratops", CashPerSecond = 450_000, GrowTime = 360, SellValue = 27_000_000 },
	Cassowary = { Name = "Cassowary", Rarity = "Epic", Model = "Cassowary", CashPerSecond = 700_000, GrowTime = 600, SellValue = 42_000_000 },
	Spinosaurus = { Name = "Spinosaurus", Rarity = "Epic", Model = "Spinosaurus", CashPerSecond = 9_000_000, GrowTime = 720, SellValue = 540_000_000 },
	Shoebill = { Name = "Shoebill", Rarity = "Epic", Model = "Shoebill", CashPerSecond = 95_000_000, GrowTime = 8100, SellValue = 5_700_000_000 },
	TRex = { Name = "T-Rex", Rarity = "Legendary", Model = "TRex", CashPerSecond = 130_000_000, GrowTime = 19800, SellValue = 7_800_000_000 },
	-- Zone 8 (Ocean)
	Goldfish = { Name = "Goldfish", Rarity = "Epic", Model = "Goldfish", CashPerSecond = 200_000, GrowTime = 90, SellValue = 12_000_000 },
	Crab = { Name = "Crab", Rarity = "Epic", Model = "Crab", CashPerSecond = 300_000, GrowTime = 180, SellValue = 18_000_000 },
	Jellyfish = { Name = "Jellyfish", Rarity = "Epic", Model = "Jellyfish", CashPerSecond = 500_000, GrowTime = 300, SellValue = 30_000_000 },
	Swordfish = { Name = "Swordfish", Rarity = "Epic", Model = "Swordfish", CashPerSecond = 1_200_000, GrowTime = 480, SellValue = 72_000_000 },
	Blobfish = { Name = "Blobfish", Rarity = "Epic", Model = "Blobfish", CashPerSecond = 1_500_000, GrowTime = 660, SellValue = 90_000_000 },
	Shark = { Name = "Shark", Rarity = "Epic", Model = "Shark", CashPerSecond = 25_000_000, GrowTime = 9000, SellValue = 1_500_000_000 },
	Anglerfish = { Name = "Anglerfish", Rarity = "Epic", Model = "Anglerfish", CashPerSecond = 32_000_000, GrowTime = 10800, SellValue = 1_920_000_000 },
	Whale = { Name = "Whale", Rarity = "Legendary", Model = "Whale", CashPerSecond = 180_000_000, GrowTime = 21600, SellValue = 10_800_000_000 },
	-- Zone 9 (Space)
	Tiger = { Name = "Tiger", Rarity = "Legendary", Model = "Tiger", CashPerSecond = 1_000_000, GrowTime = 120, SellValue = 60_000_000 },
	Gorilla = { Name = "Gorilla", Rarity = "Legendary", Model = "Gorilla", CashPerSecond = 1_500_000, GrowTime = 240, SellValue = 90_000_000 },
	Bull = { Name = "Bull", Rarity = "Legendary", Model = "Bull", CashPerSecond = 2_200_000, GrowTime = 420, SellValue = 132_000_000 },
	Giraffe = { Name = "Giraffe", Rarity = "Legendary", Model = "Giraffe", CashPerSecond = 3_500_000, GrowTime = 780, SellValue = 210_000_000 },
	Raiju = { Name = "Raiju", Rarity = "Legendary", Model = "Raiju", CashPerSecond = 45_000_000, GrowTime = 9000, SellValue = 2_700_000_000 },
	Elephant = { Name = "Elephant", Rarity = "Legendary", Model = "Elephant", CashPerSecond = 60_000_000, GrowTime = 10800, SellValue = 3_600_000_000 },
	Brachiosaurus = { Name = "Brachiosaurus", Rarity = "Legendary", Model = "Brachiosaurus", CashPerSecond = 250_000_000, GrowTime = 25200, SellValue = 15_000_000_000 },
	Mosasaurus = { Name = "Mosasaurus", Rarity = "Legendary", Model = "Mosasaurus", CashPerSecond = 1_000_000_000, GrowTime = 43200, SellValue = 60_000_000_000 },
	-- Shop only: the Dullahan Egg (shopConfig.DullahanEgg). No zone drops these.
	Chupacabra = { Name = "Chupacabra", Rarity = "Epic", Model = "Chupacabra", CashPerSecond = 1_500_000, GrowTime = 30, SellValue = 90_000_000 },
	Lindworm = { Name = "Lindworm", Rarity = "Epic", Model = "Lindworm", CashPerSecond = 6_000_000, GrowTime = 60, SellValue = 360_000_000 },
	Amphiptere = { Name = "Amphiptere", Rarity = "Legendary", Model = "Amphiptere", CashPerSecond = 40_000_000, GrowTime = 120, SellValue = 2_400_000_000 },
	Dullahan = { Name = "Dullahan", Rarity = "Legendary", Model = "Dullahan", CashPerSecond = 200_000_000, GrowTime = 300, SellValue = 12_000_000_000 },
}

-- Lowest to highest; the Index lists animals in this order.
-- Every animal earns this many times its CashPerSecond. Keep income stable while tuning specific bottlenecks;
-- docs/economy-balance.md records the offline model's assumptions and results, not measured player times.
AnimalsConfig.IncomeMultiplier = 1.5

AnimalsConfig.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

--[[
	Mutations, on top of size: every egg rolls one when the boss drops it (like its size) and hatches into an
	animal with the same one. Each has its own models: ReplicatedStorage.Assets.Animals.<key> and Assets.Eggs.<key>
	(an animal or egg missing from a mutation's folder uses its Normal one).
	Name: put in front of the animal's name ("Gold Bear"); Normal has none.
	Chance: how likely it is (relative to the others); 0: never rolled (Toxic only comes from the Hacker event).
	Multiplier: times its income and sell value (stacks with its size's).
	Color: its name's colour where it's shown.
]]
AnimalsConfig.Mutations = {
	Normal = { Name = "", Chance = 1000, Multiplier = 1, Color = Color3.fromRGB(255, 255, 255) },
	Gold = { Name = "Gold", Chance = 60, Multiplier = 2, Color = Color3.fromRGB(255, 200, 40) },
	Toxic = { Name = "Toxic", Chance = 0, Multiplier = 3, Color = Color3.fromRGB(120, 255, 60) }, -- (only from the Hacker event)
	Ruby = { Name = "Ruby", Chance = 10, Multiplier = 5, Color = Color3.fromRGB(255, 40, 80) },
	Diamond = { Name = "Diamond", Chance = 4, Multiplier = 8, Color = Color3.fromRGB(110, 230, 255) },
}
AnimalsConfig.MutationOrder = { "Normal", "Gold", "Toxic", "Ruby", "Diamond" } -- lowest to highest

-- How active animals wander around your plot.
AnimalsConfig.Plot = {
	FloorGap = 0.05, -- studs between the floor and an animal's feet
	-- Walking, like ClimbForAnimals: a straight line to a random spot at a steady speed, turning to face it over the
	-- first TurnTime seconds, its walk animation at its normal speed; then it stands a while.
	Speed = 5, -- studs per second while walking (ClimbForAnimals: 5 for every animal)
	MaxSpeedScale = 1, -- bigger ones walk up to this many times faster (1 = all the same, like ClimbForAnimals)
	TurnTime = 0.25, -- seconds to turn and face where it's walking
	WalkAnimationSpeed = 1, -- times its walk animation's normal speed
	TurnSpeed = 4, -- how quickly they turn to face you while you stand with them (higher = snappier)
	PauseTime = { Min = 2, Max = 5 }, -- seconds they stand (playing their idle) between walks
	EdgeMargin = 1, -- studs the whole animal keeps from the plot's fences (on top of its own size: PlotArea.ModelReach)
	MaxMoveDistance = 300, -- animals further than this from your camera don't move (on your screen)
	-- Each walk heads for a spot with room (picked once as it sets off; on the way it can pass through others).
	Avoid = {
		RadiusShare = 0.7, -- how much of its box (half its widest side) counts as its body
		TargetTries = 6, -- random spots it compares, going for the one furthest from the rest
	},
	-- Animals on other players' plots don't walk on your screen: they stand where their owner placed them, idling.
	-- Sea animals swim this many studs over the floor (bobbing a little) instead of walking on it.
	Swimmers = { Goldfish = true, Mosasaurus = true, Seal = true, Shark = true, Swordfish = true, Whale = true, Jellyfish = true },
	SwimHeight = 1.5,
	SwimBob = 0.3, -- studs
	SwimBobTime = 2.5, -- seconds for one bob
}

-- Enabled: what animals earn piles up on the plot's CashButton until its owner steps on the button's TouchPart.
-- Disabled (on standby): animals pay straight into their cash, and the CashButton models are put away in
-- ServerStorage.DisabledCashButtons when the server starts (nothing's deleted; set it back to true to use them).
AnimalsConfig.CashButton = {
	Enabled = true,
	MaxDistance = 80, -- studs away its "$1.2K" label shows
	Cooldown = 0.5, -- seconds between collects (so touching it doesn't collect every frame)
}

AnimalsConfig.ToolScale = 1 -- how big an animal is when it's held, as a share of how big it is on the plot (like ClimbForAnimals: the same)
AnimalsConfig.HoldGap = 0.25 -- studs between your hand and the bottom of a held animal or egg (it sits on your hand)
-- Holding an animal shows a see-through copy of it where it'll go on your plot (where you point, at its size).
-- The see-through animal showing where it'll go while you hold one. On a touch screen dragging moves it and a tap puts
-- it out where it's tapped (hotbarConfig.TouchDrag).
AnimalsConfig.PlacementPreview = { Transparency = 0.5 }

--[[
	Size (saved as each egg's and animal's Weight): every egg rolls its own when the boss drops it, like
	ClimbForAnimals. It keeps it in your inventory and hatches into an animal of the same size. 1 = normal.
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
AnimalsConfig.Size = {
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
	-- Share of the growth from feeding that shows on its size (fully fed = 3x the weight: 0.35 looks 1.7x as big).
	FedShown = 0.35,
	BaseKg = { Common = 1, Uncommon = 1.5, Rare = 2.5, Epic = 4, Legendary = 6 },
	Earning = { Cut = 5, Below = 1.7, Above = 1.2 },
	HatchTime = { Flat = 2, Mid = 6, MidExponent = 1.389, HighExponent = 0.72, HighMultiplier = 4.6, Max = 20 },
}

-- How likely a size tier is (relative) for a rarity, with sizes no bigger than cap.
local function sizeTierChance(tier, rarity: string?, cap: number): number
	if tier.Min > cap then
		return 0
	end
	local boost = rarity and AnimalsConfig.Size.BigBoost[rarity] or 1
	return tier.Chance * (if tier.Min > 1.05 then boost else 1)
end

-- Public Methods
-- The odds (0-1) of each size tier for a rarity, in the Tiers' order: what RollWeight rolls with, and what the Lava
-- Egg's Odds Info shows. (DoubleChance comes after it.)
function AnimalsConfig.SizeOdds(rarity: string): { { Min: number, Max: number, Chance: number } }
	local settings = AnimalsConfig.Size
	local total = 0
	for _, tier in settings.Tiers do
		total += sizeTierChance(tier, rarity, settings.MaxSize)
	end
	local odds = {}
	for _, tier in settings.Tiers do
		table.insert(odds, { Min = tier.Min, Max = tier.Max, Chance = sizeTierChance(tier, rarity, settings.MaxSize) / total })
	end
	return odds
end

-- A new size for one of this animal's eggs (two decimals). maxSize (a zone's Egg.MaxSize, zonesConfig): no bigger
-- than that: tiers starting above it can't be rolled, and doubling stops at it (so the first zones can't hand out
-- giants that break their economy).
function AnimalsConfig.RollWeight(animalId: string, maxSize: number?): number
	local settings = AnimalsConfig.Size
	local cap = math.min(maxSize or settings.MaxSize, settings.MaxSize)
	local animal = AnimalsConfig.Animals[animalId]
	local function weight(tier): number
		return sizeTierChance(tier, animal and animal.Rarity, cap)
	end
	local total = 0
	for _, tier in settings.Tiers do
		total += weight(tier)
	end
	local pick = math.random() * total
	local chosen = settings.Tiers[1]
	for _, tier in settings.Tiers do
		pick -= weight(tier)
		if pick <= 0 and weight(tier) > 0 then
			chosen = tier
			break
		end
	end
	local size = math.min(chosen.Min + math.random() * (chosen.Max - chosen.Min), cap)
	while math.random() < settings.DoubleChance and size * 2 <= cap do
		size *= 2
	end
	return math.round(size * 100) / 100
end

-- The odds (0-1) of each mutation: what RollMutation rolls with, and what the Lava Egg's Odds Info shows.
function AnimalsConfig.MutationOdds(): { [string]: number }
	local total = 0
	for _, mutation in AnimalsConfig.Mutations do
		total += mutation.Chance
	end
	local odds = {}
	for key, mutation in AnimalsConfig.Mutations do
		odds[key] = mutation.Chance / total
	end
	return odds
end

-- A new mutation for an egg (a key of Mutations), by their Chances.
function AnimalsConfig.RollMutation(): string
	local odds = AnimalsConfig.MutationOdds()
	local pick = math.random()
	for _, key in AnimalsConfig.MutationOrder do
		pick -= odds[key]
		if pick <= 0 then
			return key
		end
	end
	return "Normal"
end

-- A saved mutation, or Normal for animals and eggs from before mutations (or one that's been removed).
function AnimalsConfig.MutationOf(mutation: string?): string
	return if mutation and AnimalsConfig.Mutations[mutation] then mutation else "Normal"
end

-- "Bear", "Gold Bear"
function AnimalsConfig.DisplayName(animalId: string, mutation: string?): string
	local animal = AnimalsConfig.Animals[animalId]
	local prefix = AnimalsConfig.Mutations[AnimalsConfig.MutationOf(mutation)].Name
	local name = if animal then animal.Name else animalId
	return if prefix ~= "" then `{prefix} {name}` else name
end

-- Any name that starts with a mutation's word ("Gold Bear", "Toxic Parrot Egg"): that word in its mutation's colour
-- (rich text: the label needs RichText on; the rest keeps the label's or the surrounding font's colour).
function AnimalsConfig.PaintMutation(text: string): string
	for _, key in AnimalsConfig.MutationOrder do
		local mutation = AnimalsConfig.Mutations[key]
		local word = mutation.Name
		if word ~= "" and text:sub(1, #word + 1) == `{word} ` then
			return `<font color="#{mutation.Color:ToHex()}">{word}</font>{text:sub(#word + 1)}`
		end
	end
	return text
end

-- "Bear", "Gold Bear" with "Gold" in its colour (rich text).
function AnimalsConfig.RichName(animalId: string, mutation: string?): string
	return AnimalsConfig.PaintMutation(AnimalsConfig.DisplayName(animalId, mutation))
end

-- Its model (ReplicatedStorage.Assets.Animals.<mutation>, or the Normal one if that mutation has none).
function AnimalsConfig.Template(animalId: string, mutation: string?): Model?
	local animal = AnimalsConfig.Animals[animalId]
	local folder = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Animals")
	if not animal or not folder then
		return nil
	end
	local mutated = folder:FindFirstChild(AnimalsConfig.MutationOf(mutation))
	local normal = folder:FindFirstChild("Normal")
	return (mutated and mutated:FindFirstChild(animal.Model)) or (normal and normal:FindFirstChild(animal.Model)) or nil
end

-- Its scale on the plot at this weight: like ClimbForAnimals, its model's own size times its rolled one. Fed
-- (baseWeight: its size before feeding), only Size.FedShown of what feeding added shows, so a fully fed one looks a
-- good bit bigger without towering over the plot (its kg and $/s still count the whole weight).
function AnimalsConfig.PlotScale(_animalId: string, template: Model, weight: number?, baseWeight: number?): number
	return template:GetScale() * AnimalsConfig.ShownScale(AnimalsConfig.ShownWeight(weight, baseWeight))
end

-- The weight its size is drawn at: its rolled size plus Size.FedShown of what feeding added.
function AnimalsConfig.ShownWeight(weight: number?, baseWeight: number?): number?
	if not weight or not baseWeight or baseWeight <= 0 or weight <= baseWeight then
		return weight
	end
	return baseWeight + (weight - baseWeight) * AnimalsConfig.Size.FedShown
end

-- How big it looks for its size (the real size clamped to MinShown-MaxShown).
function AnimalsConfig.ShownScale(weight: number?): number
	return math.clamp(weight or 1, AnimalsConfig.Size.MinShown, AnimalsConfig.Size.MaxShown)
end

-- What its size does to its income and sell value (1 for a normal one).
function AnimalsConfig.ValueMultiplier(weight: number?): number
	local earning = AnimalsConfig.Size.Earning
	local size = weight or 1
	if size <= 0 then
		return 0
	elseif size <= earning.Cut then
		return size ^ earning.Below
	end
	return (size / earning.Cut) ^ earning.Above * earning.Cut ^ earning.Below
end

-- How many times as long its egg takes to grow (1 up to HatchTime.Flat).
function AnimalsConfig.HatchMultiplier(weight: number?): number
	local settings = AnimalsConfig.Size.HatchTime
	local size = weight or 1
	if size <= settings.Flat then
		return 1
	elseif size <= settings.Mid then
		return (size / settings.Flat) ^ settings.MidExponent
	end
	return math.min((size / settings.Mid) ^ settings.HighExponent * settings.HighMultiplier, settings.Max)
end

-- How high above the plot floor this animal model's pivot sits with its feet on the floor (FloorGap), or for a
-- swimmer, SwimHeight over it.
function AnimalsConfig.GroundHeight(animalId: string, model: Model): number
	local boxCFrame, boxSize = model:GetBoundingBox()
	local pivotAboveBottom = model:GetPivot().Position.Y - (boxCFrame.Position.Y - boxSize.Y / 2)
	local plot = AnimalsConfig.Plot
	return pivotAboveBottom + (if plot.Swimmers[animalId] then plot.SwimHeight else plot.FloorGap)
end

-- What its size does to its value, counting growth from feeding one for one: baseWeight is its size before its
-- first bite (feedingConfig), so a fed animal is worth its rolled size's value times how much it's grown since
-- (twice the size, twice the money). Without one (never fed) it's just ValueMultiplier.
function AnimalsConfig.GrownMultiplier(weight: number?, baseWeight: number?): number
	if not baseWeight or baseWeight <= 0 then
		return AnimalsConfig.ValueMultiplier(weight)
	end
	return AnimalsConfig.ValueMultiplier(baseWeight) * math.max(weight or baseWeight, 0) / baseWeight
end

-- What this animal earns a second at this size and mutation (animals saved before sizes count as 1); baseWeight
-- is its size before feeding, if it's been fed (GrownMultiplier). Never below $1/s. Under $100 it keeps one
-- decimal, so every bite of feeding shows ($5 -> $5.1 -> $5.2...); above that it's whole dollars.
function AnimalsConfig.Income(animalId: string, weight: number?, mutation: string?, baseWeight: number?): number
	local animal = AnimalsConfig.Animals[animalId]
	if not animal then
		return 0
	end
	local mutationMultiplier = AnimalsConfig.Mutations[AnimalsConfig.MutationOf(mutation)].Multiplier
	local income = animal.CashPerSecond * AnimalsConfig.GrownMultiplier(weight, baseWeight) * mutationMultiplier * AnimalsConfig.IncomeMultiplier
	income = if income < 100 then math.round(income * 10) / 10 else math.round(income)
	return math.max(income, 1)
end

-- "$5/s", "$5.4/s", "$1.2K/s"
function AnimalsConfig.IncomeText(income: number): string
	if income < 100 and income % 1 ~= 0 then
		return `${string.format("%.1f", income)}/s`
	end
	return `${NumberShortner(income)}/s`
end

-- "0.003 kg", "0.85 kg", "27.4 kg", "10,925 kg"
function AnimalsConfig.WeightText(animalId: string, weight: number?): string
	local animal = AnimalsConfig.Animals[animalId]
	local kg = (animal and AnimalsConfig.Size.BaseKg[animal.Rarity] or 1) * (weight or 1) ^ 3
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

return AnimalsConfig
