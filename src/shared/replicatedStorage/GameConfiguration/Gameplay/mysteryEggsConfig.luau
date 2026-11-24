-- Config
local animalsConfig = require(script.Parent.animalsConfig)

local MysteryEggsConfig = {}

--[[
	Mystery eggs (the shop's paid packs): bought, one is just "Lava Egg". What's inside (animal, mutation, size) isn't
	decided until it hatches, then the roll plays over it (Roll, below) and lands on it.

	A new pack: add it here, give its shop offers Grant = { Type = "ShopEgg", Pack = "<its key>", Amount = n }, and
	give it an odds screen like the Lava Egg's (EggOddsController): paid random items have to show every outcome's
	odds before buying.
	EggId: its own id in eggsConfig (never an animal's id; don't rename it once any have been sold).
	Name: "<Name> Egg".   ModelAnimal: whose egg model and icon it wears (Assets.Eggs, eggIconsConfig).
	Rarity: what's shown on it (not what's inside).   SkipRarity: which Skip product skips it (eggsConfig.Skip).
	GrowTime: seconds it grows, the same whatever's inside so the timer gives nothing away.
	Color: its shell pieces.   Odds: weights, in the shop card's order.
	Pity (optional): every PityAt hatches without a Lucky animal, the next is one. DataKey: where the count is saved
	(it needs adding to the profile's DataTemplate).
]]
MysteryEggsConfig.Packs = {
	Lava = {
		EggId = "LavaEgg",
		Name = "Lava",
		ModelAnimal = "Dullahan",
		Rarity = "Exclusive",
		SkipRarity = "Epic", -- (79: what 9 in 10 of these cost to skip when the animal was known)
		GrowTime = 50, -- (what its four animals' own times average out to at these odds)
		Color = Color3.fromRGB(255, 110, 40),
		Odds = {
			{ Animal = "Chupacabra", Weight = 60 },
			{ Animal = "Lindworm", Weight = 30 },
			{ Animal = "Amphiptere", Weight = 9 },
			{ Animal = "Dullahan", Weight = 1 },
		},
		Pity = {
			DataKey = "ShopEggPity",
			PityAt = 25, -- hatches in a row without a Lucky animal before one is guaranteed
			Lucky = { Amphiptere = true, Dullahan = true }, -- what counts (the rare ones)
		},
	},
}

--[[
	The roll (EggRollController), where the egg was: the pack's animals flick by one at a time, slowing to a stop on
	the one it hatched, then the usual hatch reveal. The label is ReplicatedStorage.Assets.Vfx[Template], made in
	Studio. It never fakes a near miss: the animal just before the result is picked by the real odds.
]]
MysteryEggsConfig.Roll = {
	Template = "EggRoll",
	Steps = 22, -- animals that flick by, the result last
	FirstStep = 0.05, -- seconds the first one shows...
	LastStep = 0.36, -- ...slowing to this for the last before the result
	SlowPower = 3, -- higher = stays fast for longer, then brakes harder
	Hold = 0.6, -- seconds it rests on the result before the reveal takes over
	Size = 5, -- studs across, so big and small animals flick by the same size
	Lift = 1.5, -- studs off the ground
	Turn = 25, -- degrees each one is turned from facing the owner, so you see its shape
	Pop = 1.15, -- each one lands this big and settles...
	LandPop = 1.35, -- ...the result this big...
	PopTime = 0.12, -- ...over this many seconds
	-- A black highlight on them: solid silhouettes while it rolls, then the fill fades off the result as it lands
	-- (over RevealTime seconds), leaving the black outline. Rolling = 1 for only the outline all the way through.
	Highlight = {
		Color = Color3.new(0, 0, 0),
		Rolling = 0, -- the fill's transparency while it rolls (0 = solid black)
		Outline = 0, -- the outline's transparency
		RevealTime = 0.25,
	},
	TickSound = "UI/Tick", -- under SoundService.src.Sfx; its pitch climbs as the roll slows
	TickPitch = { Min = 0.9, Max = 1.4 },
	LandSound = "UI/Whoosh",
	Distance = 120, -- studs from your camera you hear it
}

-- Public Methods
-- Seconds the whole roll takes.
function MysteryEggsConfig.RollDuration(): number
	local total = MysteryEggsConfig.Roll.Hold
	for step = 1, MysteryEggsConfig.Roll.Steps - 1 do
		total += MysteryEggsConfig.StepTime(step)
	end
	return total
end

-- Seconds that step shows.
function MysteryEggsConfig.StepTime(step: number): number
	local roll = MysteryEggsConfig.Roll
	local along = (step - 1) / math.max(roll.Steps - 2, 1)
	return roll.FirstStep + (roll.LastStep - roll.FirstStep) * along ^ roll.SlowPower
end

-- The odds (0-1) of each animal in a pack, in its order, for someone who's hatched misses in a row without a Lucky
-- one: the server rolls with these and the shop shows them, so they can't differ.
function MysteryEggsConfig.Odds(packId: string, misses: number): { { Animal: string, Chance: number } }
	local pack = MysteryEggsConfig.Packs[packId]
	local pity = pack.Pity
	local guaranteed = pity ~= nil and misses + 1 >= pity.PityAt
	local function possible(animalId: string): boolean
		return not guaranteed or pity.Lucky[animalId] == true
	end
	local total = 0
	for _, entry in pack.Odds do
		total += if possible(entry.Animal) then entry.Weight else 0
	end
	local odds = {}
	for _, entry in pack.Odds do
		table.insert(odds, { Animal = entry.Animal, Chance = if possible(entry.Animal) then entry.Weight / total else 0 })
	end
	return odds
end

-- The animals that flick by, ending on the result.
function MysteryEggsConfig.Sequence(packId: string, result: string, random: Random): { string }
	local pack = MysteryEggsConfig.Packs[packId]
	local order, others, weight = {}, {}, 0
	for _, entry in pack.Odds do
		table.insert(order, entry.Animal)
		if entry.Animal ~= result then
			table.insert(others, entry)
			weight += entry.Weight
		end
	end
	random:Shuffle(order)

	local before = result
	local pick = random:NextNumber() * weight
	for _, entry in others do
		before = entry.Animal
		pick -= entry.Weight
		if pick <= 0 then
			break
		end
	end

	local steps = MysteryEggsConfig.Roll.Steps
	local sequence = table.create(steps)
	sequence[steps], sequence[steps - 1] = result, before
	for step = steps - 2, 1, -1 do
		local animal = order[(step - 1) % #order + 1]
		if animal == sequence[step + 1] then
			animal = order[step % #order + 1] -- never the same one twice running
		end
		sequence[step] = animal
	end
	return sequence
end

for packId, pack in MysteryEggsConfig.Packs do
	assert(not animalsConfig.Animals[pack.EggId], `[mysteryEggsConfig] {packId}'s EggId is an animal's id`)
end

return MysteryEggsConfig
