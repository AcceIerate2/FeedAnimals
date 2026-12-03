-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Config
local animalsConfig = require(script.Parent.animalsConfig)
local mysteryEggsConfig = require(script.Parent.mysteryEggsConfig)
local rarityColors = require(script.Parent.Parent.General.rarityColors)

local EggsConfig = {}

--[[
	Every animal has an egg for each mutation (animalsConfig.Mutations), named after the animal, growing for its
	GrowTime (all set in animalsConfig). A Normal egg's id is the animal's id ("Bear"), a mutated one's adds its
	mutation ("Bear:Gold"). Which animals a boss drops is in zonesConfig (Egg.Odds); the mutation is rolled.
	Animal / Mutation: what it hatches into. Color: its shell pieces when it hatches (its mutation's colour,
	or its rarity's for a Normal one).
	And one egg for each mystery pack (mysteryEggsConfig): Mystery is its pack. It has no Animal: what's inside isn't
	decided until it hatches, so nothing can show it early. ModelAnimal: whose egg model and icon it wears.
]]
EggsConfig.Eggs = {}

-- Public Methods
-- The egg id for this animal with this mutation.
function EggsConfig.EggId(animalId: string, mutation: string?): string
	local key = animalsConfig.MutationOf(mutation)
	return if key == "Normal" then animalId else `{animalId}:{key}`
end

for animalId, animal in animalsConfig.Animals do
	for mutationKey, mutation in animalsConfig.Mutations do
		EggsConfig.Eggs[EggsConfig.EggId(animalId, mutationKey)] = {
			Animal = animalId,
			Mutation = mutationKey,
			Name = animalsConfig.DisplayName(animalId, mutationKey),
			Rarity = animal.Rarity,
			Color = if mutationKey == "Normal" then rarityColors[animal.Rarity] or rarityColors.Common else mutation.Color,
			GrowTime = animal.GrowTime,
		}
	end
end

for packId, pack in mysteryEggsConfig.Packs do
	EggsConfig.Eggs[pack.EggId] = {
		Mystery = packId,
		ModelAnimal = pack.ModelAnimal,
		Mutation = "Normal",
		Name = pack.Name,
		Rarity = pack.Rarity,
		SkipRarity = pack.SkipRarity,
		Color = pack.Color,
		GrowTime = pack.GrowTime,
	}
end

-- Whose egg model and icon it wears.
function EggsConfig.LooksLike(eggId: string): string?
	local egg = EggsConfig.Eggs[eggId]
	return egg and (egg.ModelAnimal or egg.Animal)
end

-- Its weight as shown: "???" for a mystery egg (its size is rolled when it hatches).
function EggsConfig.WeightText(eggId: string, weight: number?): string
	local egg = EggsConfig.Eggs[eggId]
	if egg and egg.Mystery then
		return "???"
	end
	return animalsConfig.WeightText(if egg then egg.Animal else "", weight)
end

-- Like ClimbForAnimals, every egg shows at its own model's size (ReplicatedStorage.Assets.Eggs), times its rolled
-- size. Size is a normal egg, for eggs with no model yet; plot spots are saved as where its middle sits.
EggsConfig.Size = Vector3.new(2.7, 3, 2.7)
-- Egg prompts (Pick Up, Hatch) sit this many studs above the egg's bottom (on its "PromptSpot" attachment), not at
-- its middle, so they're in reach however big it is.
EggsConfig.PromptHeight = 2
-- Where its prompt goes, from its middle, for an egg this tall (never above its middle).
function EggsConfig.PromptOffset(height: number): Vector3
	return Vector3.new(0, -height / 2 + math.min(EggsConfig.PromptHeight, height / 2), 0)
end
EggsConfig.MaxPlaced = nil -- eggs growing on your plot at once (nil: no limit, like ClimbForAnimals; room on the plot is the only limit)

-- How many eggs this player can grow at once (math.huge: no limit).
function EggsConfig.MaxPlacedFor(_player: Player?): number
	return EggsConfig.MaxPlaced or math.huge
end
-- Placing: an egg goes right where they point (no snapping). Each egg takes room as wide as its THINNEST side as you
-- see it (Footprint: wings and tails don't count; no room kept for growing); all of that inside the fences (EdgeMargin
-- in: near the fence it stops at the edge), and Spacing clear of every other egg's (the preview is
-- tinted red there). Animals don't block eggs.
EggsConfig.Spacing = 0.3 -- studs kept clear between placed eggs' sides (just enough that their prompts don't stack)
EggsConfig.EdgeMargin = 0.5 -- studs eggs keep from the plot's fences
EggsConfig.PreviewTransparency = 0.5 -- the see-through egg showing where it'll go while you hold one
-- On a touch screen: the first tap shows that see-through egg there; tapping again within this many studs of it
-- places it (anywhere else just moves it).
EggsConfig.TapAgainDistance = 4
-- Where it can't go, that see-through egg is tinted this colour (a Highlight: Fill is how see-through the tint is).
EggsConfig.PreviewBlocked = { Color = Color3.fromRGB(255, 60, 60), Fill = 0.35 }
-- Like ClimbForAnimals: a placed egg goes down at its own size and grows over its countdown to Multiplier times
-- that, a springy step each StepTime seconds (on each player's screen).
EggsConfig.Grow = {
	Multiplier = 1.3, -- how big it ends up, as a share of the size it was placed at
	StepTime = 1, -- seconds between its springy steps
	Damping = 0.35, -- the spring on each step (lower = bouncier)
	Frequency = 3,
}
EggsConfig.HeldScale = 1 -- an egg in your hand is this share of how big it looks on the ground (1 = the same)

-- How eggs look: drawn (on each player's screen) as their egg model, rocking slowly side to side on the ground
-- and on plots. Eggs in hand just sit there.
EggsConfig.Animation = {
	Distance = 200, -- studs from your camera eggs are kept up to date within (growing, flying out)
}
-- The red clock beside a growing egg's countdown (VectorPacks "Clock Outline 256", the red gamepass one).
EggsConfig.TimerIcon = "rbxassetid://119426088994532"
EggsConfig.PlaceSound ={ Id = "rbxassetid://139990035476921", Volume = 0.8 } -- plays when your egg is placed
--[[
	How an egg hatches (on everyone's screen), like ClimbForAnimals: it shakes Cracks times, each with the crack
	sound: a quick jiggle tipped one random way (side to side or front and back) on its base, harder and with more
	jiggles each time (the 1st once, the 2nd twice...), the pauses between them getting shorter. Then it pops
	(puffs up and vanishes) as a few pieces of shell are knocked up and out, and the animal comes out.
]]
EggsConfig.Hatch = {
	Cracks = 3,
	CrackSound = "rbxassetid://9113959343",
	CrackVolume = 1,
	Shake = {
		Angle = { Min = 7, Max = 10 }, -- degrees it tips (random in between)...
		Grow = 3, -- ...plus this many more on each shake after the first
		JiggleTime = 0.045, -- seconds for one tip (each jiggle is there and back)
		Pause = 0.6, -- seconds after the 1st shake...
		PauseShrink = 0.13, -- ...this much shorter after each one
	},
	PopScale = 1.3, -- it puffs up to this size...
	PopTime = 0.12, -- ...as it vanishes, over this many seconds
	-- The pieces of shell knocked off as it pops, in its colour (sizes are shares of the egg's size).
	Pieces = 3,
	PieceSize = { Min = Vector3.new(0.18, 0.12, 0.18), Max = Vector3.new(0.32, 0.24, 0.32) },
	PieceSpeed = { Min = 18, Max = 26 }, -- studs per second
	PieceLife = 1.1, -- seconds before they're gone (the last FadeTime fading out)
	PieceFadeTime = 0.25,
	RevealDelay = 0.12, -- seconds after the pop until the animal comes out
}

-- Seconds of shaking: every shake's jiggles plus the pauses after them.
function EggsConfig.ShakeDuration(): number
	local shake = EggsConfig.Hatch.Shake
	local total = 0
	for index = 1, EggsConfig.Hatch.Cracks do
		total += shake.JiggleTime * 2 * index + math.max(shake.Pause - index * shake.PauseShrink, 0)
	end
	return total
end

-- Seconds from tapping Hatch until the egg's gone (the server removes it then; a little slack for lag).
EggsConfig.HatchTime = EggsConfig.ShakeDuration() + EggsConfig.Hatch.PopTime + 0.3

-- Then the animal comes out with spinning rays behind it, big, playing its idle and facing its owner; then it
-- comes back down onto the ground where its egg was, shrinking back to its plot size, and goes out on their plot
-- there (AnimalService; it's saved straight away, and goes in their backpack instead if the plot's full).
EggsConfig.Reveal = {
	Sound = "rbxassetid://80854650043151", -- plays from the animal as it comes out
	SoundVolume = 1,
	Scale = 1.5, -- times its plot size while it shows off (back to normal by the time it lands)
	RiseTime = 0.35, -- seconds it takes to come up out of the egg
	Rise = 1, -- studs it lifts off the ground where its egg was
	FloatTime = 1.4, -- seconds it floats facing its owner
	Bob = 0.25, -- studs it bobs while floating
	LandTime = 0.45, -- seconds it takes to come back down onto the plot (the shine dying away as it does)
	-- The shine round it while it shows off: light streaks shooting up, big four-point twinkles, little orbs and
	-- a soft glow. Built in Studio as ReplicatedStorage.Assets.Vfx[Template] (an invisible part of ParticleEmitters;
	-- tweak their looks there; EmitCount gives a burst, EmitDelay staggers its start in seconds). The part is put on the
	-- animal's middle at Spread times its size, and every particle is sized for an animal BaseSize studs across
	-- (bigger ones get bigger particles).
	Vfx = {
		Template = "HatchReveal",
		BaseSize = 4,
		Spread = 1.25,
		-- Start replenishing the layers only once the animal reaches its floating pose.
		-- Keep the opening burst unchanged; stop replenishing when landing begins.
		SustainRates = { Twinkle = 7, Orbs = 8, Streaks = 5, Rays = 3 },
	},
}

-- Seconds a mystery egg's roll adds between the pop and the reveal (0 for any other egg).
function EggsConfig.RollTime(eggId: string?): number
	local egg = eggId and EggsConfig.Eggs[eggId]
	return if egg and egg.Mystery then mysteryEggsConfig.RollDuration() else 0
end

-- Seconds from tapping Hatch until the animal is out on the plot (the whole hatch, its roll, and the reveal).
function EggsConfig.RevealDuration(eggId: string?): number
	local reveal = EggsConfig.Reveal
	local hatch = EggsConfig.Hatch
	return EggsConfig.RollTime(eggId) + EggsConfig.ShakeDuration() + hatch.PopTime + hatch.RevealDelay + reveal.RiseTime + reveal.FloatTime + reveal.LandTime
end
-- Developer Product that finishes every growing egg at once (the Eggs frame's Grow All). 0 = not set up yet.
EggsConfig.GrowAllProductId = 3734147950
EggsConfig.GrowAllDisplayPrice = 199 -- shown only while there's no product

-- Skipping ONE growing egg: it finishes and hatches on the spot. One Developer Product per rarity (rarer eggs grow
-- longer, so cost more). Bought from the egg's "Hatch Now / Skip" prompt on the plot, or its card's Skip button in
-- the Eggs frame. 0 = not set up yet.
EggsConfig.Skip = {
	Common = { ProductId = 3734147888, DisplayPrice = 9 },
	Uncommon = { ProductId = 3734147900, DisplayPrice = 19 },
	Rare = { ProductId = 3734147915, DisplayPrice = 39 },
	Epic = { ProductId = 3734147928, DisplayPrice = 79 },
	Legendary = { ProductId = 3734147943, DisplayPrice = 129 },
}

-- The skip product for this egg (by its rarity), or nil.
function EggsConfig.SkipFor(eggId: string)
	local key = EggsConfig.SkipKey(eggId)
	return key and EggsConfig.Skip[key]
end

-- The rarity its Skip goes by (a mystery egg's is its pack's, not what's inside).
function EggsConfig.SkipKey(eggId: string): string?
	local egg = EggsConfig.Eggs[eggId]
	return egg and (egg.SkipRarity or egg.Rarity)
end

-- Picks an animal id from odds like { Bunny = 35, Hamster = 25 }. Weights don't need to add up to 100.
function EggsConfig.Roll(odds: { [string]: number }, random: Random?): string
	local total = 0
	for _, weight in odds do
		total += weight
	end
	local pick = (random or Random.new()):NextNumber() * total
	local last
	for id, weight in odds do
		last = id
		pick -= weight
		if pick <= 0 then
			return id
		end
	end
	return last
end

-- How long this egg takes to grow at its size (bigger ones longer, animalsConfig.Size.HatchTime), for this player
-- (the x2 Growth pass halves it: shopConfig).
function EggsConfig.GrowTimeFor(eggId: string, weight: number?, player: Player?): number
	local egg = EggsConfig.Eggs[eggId]
	if not egg then
		return 0
	end
	local shopConfig = require(script.Parent.Parent.Economy.shopConfig)
	return egg.GrowTime * animalsConfig.HatchMultiplier(weight) / shopConfig.PassMultiplier(player, "DoubleGrowth", "GrowthMultiplier")
end

-- Its egg model: ReplicatedStorage.Assets.Eggs.<mutation>.<animal>Egg, or the Normal one if that mutation has
-- none yet.
function EggsConfig.Template(eggId: string): BasePart?
	local egg = EggsConfig.Eggs[eggId]
	local folder = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Eggs")
	if not egg or not folder then
		return nil
	end
	local name = `{EggsConfig.LooksLike(eggId)}Egg`
	local mutated = folder:FindFirstChild(egg.Mutation)
	local normal = folder:FindFirstChild("Normal")
	return (mutated and mutated:FindFirstChild(name)) or (normal and normal:FindFirstChild(name)) or nil
end

-- Which way its model faces: the turn it has in ReplicatedStorage.Assets.Eggs (most are turned -90°, so their
-- front looks forward). Put it on after the egg's own CFrame, or they come out side-on.
function EggsConfig.Facing(template: BasePart): CFrame
	return template.CFrame.Rotation
end

-- How big this egg is at a normal size: its model's own size (as wide as its widest side, so it can turn without
-- poking out). Eggs without a model are Size.
local baseSizes = {}
function EggsConfig.BaseSize(eggId: string): Vector3
	if baseSizes[eggId] then
		return baseSizes[eggId]
	end
	local template = EggsConfig.Template(eggId)
	if not template then
		return EggsConfig.Size -- not loaded yet: try again next time
	end
	local box = template.Size
	local width = math.max(box.X, box.Z)
	baseSizes[eggId] = Vector3.new(width, box.Y, width)
	return baseSizes[eggId]
end

-- How big it looks everywhere (on the ground, on a plot as placed, in your hand): its own size times its rolled
-- one (animalsConfig.ShownScale).
function EggsConfig.ShownSize(eggId: string, weight: number?): Vector3
	return EggsConfig.BaseSize(eggId) * animalsConfig.ShownScale(weight)
end

-- How wide an egg is for placing (as placed): its model's THINNEST side across the ground (X or Z; wings and tails
-- stick out along the other, so they don't count), at its size. Fence and egg-to-egg checks both use this.
local thinnest = {}
function EggsConfig.Footprint(eggId: string, weight: number?): number
	local side = thinnest[eggId]
	if not side then
		local template = EggsConfig.Template(eggId)
		if not template then
			return EggsConfig.ShownSize(eggId, weight).X -- not loaded yet: try again next time
		end
		side = math.min(template.Size.X, template.Size.Z)
		thinnest[eggId] = side
	end
	return side * animalsConfig.ShownScale(weight)
end

-- The sizes (animalsConfig.Size, saved as Weight) of the eggs of this kind they hold, lightest first, from their
-- saved Eggs (counts) and EggWeights ([eggId] = { weight, ... }). Eggs from before weights count as 1. The server
-- and the Sell panel both use this order, so an egg's place in it says which egg it is.
function EggsConfig.HeldWeights(eggs, eggWeights, eggId: string): { number }
	local count = eggs and eggs[eggId] or 0
	local weights = table.clone(eggWeights and eggWeights[eggId] or {})
	while #weights < count do
		table.insert(weights, 1)
	end
	table.sort(weights)
	while #weights > count do
		table.remove(weights, 1)
	end
	return weights
end

return EggsConfig
