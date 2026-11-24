-- Config
local animalsConfig = require(script.Parent.animalsConfig)

local FeedingConfig = {}

--[[
	Feeding an animal on your plot (its Feed button): it follows you around your plot eating your Fruits, a bite
	every Interval seconds, until you run out, press Stop, walk off your plot, or it's fully fed. Every bite grows it
	a little (and so it earns a little more), and once it's eaten its MaxFruits it's fully fed for good: it's then
	FullGrowth bigger than it was before its first bite.

	Rarities: per rarity, EatPerSecond (Fruits it eats a second) and MaxFruits (how much it eats to be fully fed).
	Better animals eat faster and need more. Both are for a Normal, normal-sized one:
	- Mutations: both times its mutation's Multiplier (animalsConfig.Mutations) to the MutationPower.
	- Size: MaxFruits times its size before feeding to the SizePower.
]]
FeedingConfig.Rarities = {
	Common = { EatPerSecond = 30, MaxFruits = 150 },
	Uncommon = { EatPerSecond = 60, MaxFruits = 400 },
	Rare = { EatPerSecond = 110, MaxFruits = 1_000 },
	Epic = { EatPerSecond = 220, MaxFruits = 2_500 },
	Legendary = { EatPerSecond = 450, MaxFruits = 6_000 },
}
-- While feeding: tools are put away and locked until it stops; the hotbar stays visible.
FeedingConfig.LockTools = true
FeedingConfig.Interval = 0.25 -- seconds per bite (each bite eats EatPerSecond times this)
FeedingConfig.FullGrowth = 2 -- fully fed = three times its size before its first bite (and three times its $/s), growing with every bite
FeedingConfig.SizePower = 0.75
FeedingConfig.MutationPower = 0.5 -- a Gold (x2) one eats ~1.4x as fast and needs ~1.4x as much; Diamond (x8) ~2.8x

-- While it's being fed it follows you: it walks up to this many studs from your edge (plus its own size) and
-- turns to face you, never leaving the plot.
FeedingConfig.Follow = {
	Distance = 2.5,
	SpeedMultiplier = 1.4, -- times its walking speed
	TurnSpeed = 5, -- how quickly it turns to face you (higher = snappier)
}

-- While you feed (on every screen) your right hand loops: into your pocket, pulls out an apple, holds it out to the
-- animal, which eats it in a couple of bites (it shrinks, crumbs fly), and back to your pocket for another. The
-- apple is ReplicatedStorage.Assets.FeedingApple (made in Studio; its pivot is where your palm grips it).
FeedingConfig.Hand = {
	Model = "FeedingApple",
	Cycle = 1.8, -- seconds per apple (pocket, hold out, eaten, back)
	-- The arm's poses through the cycle (At: 0-1 of the way through), eased between. Degrees: Shoulder is your upper
	-- arm raised in front of you (below 0 = back), Elbow your forearm bent up from it, Wrist your hand tipped back.
	Poses = {
		{ At = 0, Shoulder = -18, Elbow = 35, Wrist = 0 }, -- hand in your pocket
		{ At = 0.22, Shoulder = -18, Elbow = 35, Wrist = 0 },
		{ At = 0.5, Shoulder = 65, Elbow = 20, Wrist = -15 }, -- holding it out
		{ At = 0.86, Shoulder = 65, Elbow = 20, Wrist = -15 },
		{ At = 1, Shoulder = -18, Elbow = 35, Wrist = 0 }, -- back to your pocket
	},
	GrabAt = 0.14, -- when the apple appears in your hand (in your pocket)
	BitesAt = { 0.62, 0.78 }, -- when the animal takes a bite: it shrinks each one, and the last one finishes it
	MinFruitScale = 0.55, -- how small it is before its last bite
	BlendTime = 0.25, -- seconds the arm takes to start the loop (and the hand to get back) when you start feeding
	Crumbs = 5, -- bits of apple flying off each bite...
	CrumbSize = 0.18, -- ...this many studs across...
	CrumbSpeed = 6, -- ...flying out at up to this many studs/s...
	CrumbLife = 0.55, -- ...falling and fading out over this many seconds
	CrumbColors = { Color3.fromRGB(255, 244, 214), Color3.fromRGB(226, 38, 52) }, -- the inside and the skin
	Sound = "Crunch" :: string?, -- a crunch each bite: the name of a Sound in SoundService.src.Sfx.General (nil = none)
}

FeedingConfig.FullSound = "Accept" -- NotificationSounds when it's fully fed

-- Public Methods

-- How much better its rarity and mutation make it (the share of its rarity's numbers).
local function rarityOf(animalId: string)
	local animal = animalsConfig.Animals[animalId]
	return FeedingConfig.Rarities[animal and animal.Rarity or "Common"] or FeedingConfig.Rarities.Common
end

local function mutationFactor(mutation: string?): number
	local key = animalsConfig.MutationOf(mutation)
	return animalsConfig.Mutations[key].Multiplier ^ FeedingConfig.MutationPower
end

-- How much this animal eats to be fully fed, from its size before its first bite.
function FeedingConfig.MaxFruits(animalId: string, baseWeight: number?, mutation: string?): number
	local size = math.max(baseWeight or 1, 0.1) ^ FeedingConfig.SizePower
	return math.max(math.round(rarityOf(animalId).MaxFruits * mutationFactor(mutation) * size), 1)
end

-- Fruits a second it eats.
function FeedingConfig.EatPerSecond(animalId: string, mutation: string?): number
	return rarityOf(animalId).EatPerSecond * mutationFactor(mutation)
end

-- Fruits per bite (at least 1).
function FeedingConfig.EatPerBite(animalId: string, mutation: string?): number
	return math.max(math.round(FeedingConfig.EatPerSecond(animalId, mutation) * FeedingConfig.Interval), 1)
end

-- Its size after eating fed of maxFruits, from its size before its first bite.
function FeedingConfig.WeightAt(baseWeight: number, fed: number, maxFruits: number): number
	local share = math.clamp(fed / math.max(maxFruits, 1), 0, 1)
	return math.round(baseWeight * (1 + FeedingConfig.FullGrowth * share) * 1000) / 1000
end

-- How fed an animal is, shown next to its name everywhere it's listed (over it on your plot, the Animals frame,
-- the hotbar, the sell cards, its panel): "42%" in this colour (rich text).
FeedingConfig.FedColor = Color3.fromRGB(105, 255, 38)
function FeedingConfig.FedText(fullness: number?): string
	local percent = math.floor(math.clamp(fullness or 0, 0, 1) * 100)
	return `<font color="#{FeedingConfig.FedColor:ToHex()}">{percent}%</font>`
end

-- How full a saved animal ({ Animal, Mutation?, Weight, Fed?, BaseWeight? }) is, 0 to 1.
function FeedingConfig.Fullness(saved): number
	local base = saved.BaseWeight or saved.Weight or 1
	return math.clamp((saved.Fed or 0) / FeedingConfig.MaxFruits(saved.Animal, base, saved.Mutation), 0, 1)
end

return FeedingConfig
