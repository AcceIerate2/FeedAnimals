-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Config
local beesConfig = require(script.Parent.beesConfig)
local rarityColors = require(script.Parent.Parent.General.rarityColors)

local EggsConfig = {}

--[[
	Every bee has its own egg, with the bee's id: named after the bee, coloured by its rarity, growing for the
	bee's GrowTime (all set in beesConfig). Which eggs a boss drops is in zonesConfig (its Rarity and Egg.Odds).
]]
EggsConfig.Eggs = {}
for beeId, bee in beesConfig.Bees do
	EggsConfig.Eggs[beeId] = {
		Name = bee.Name,
		Rarity = bee.Rarity,
		Color = rarityColors[bee.Rarity] or rarityColors.Common,
		GrowTime = bee.GrowTime,
	}
end

-- Like ClimbForAnimals, every egg shows at its own model's size (ReplicatedStorage.Assets.Eggs) times its rolled
-- size: a castle egg is bigger than a pumpkin one. The egg models are big, so they're drawn at ModelScale of it.
EggsConfig.ModelScale = 0.45
-- A normal-sized egg, for eggs with no model yet. Plot spots are saved as where a normal one's middle sits.
EggsConfig.Size = Vector3.new(2.2, 2.8, 2.2)
EggsConfig.MaxPlaced = 8 -- eggs growing on your plot at once
EggsConfig.Spacing = 1.8 -- studs kept clear between placed eggs' sides (bigger eggs need more room)
EggsConfig.EdgeMargin = 2 -- studs eggs keep from the plot's fences
EggsConfig.PreviewTransparency = 0.5 -- the see-through egg showing where it'll go while you hold one
-- Like ClimbForAnimals: a placed egg goes down at its own size and grows over its countdown to Multiplier times
-- that, a springy step each StepTime seconds (on each player's screen).
EggsConfig.Grow = {
	Multiplier = 1.3, -- how big it ends up, as a share of the size it was placed at
	StepTime = 1, -- seconds between its springy steps
	Damping = 0.35, -- the spring on each step (lower = bouncier)
	Frequency = 3,
}
EggsConfig.HeldScale = 1 -- an egg in your hand is this share of how big it looks on the ground (1 = the same)

--[[
	How eggs look: every egg is drawn (on each player's screen) as its bee's egg model from
	ReplicatedStorage.Assets.Eggs.<beeId>: its shell, the baby inside and its particles, as tall as the egg.
	Animation: on the ground and on plots it rocks slowly side to side; the baby floats up and down inside,
	swaying a little, its tail curling up and back. Eggs in hand just sit there.
]]
EggsConfig.Animation = {
	RockAngle = 6, -- degrees it tips each way
	RockTime = 2.6, -- seconds for one rock there and back
	Bob = 0.15, -- studs (at the model's own size) the baby floats up and down
	BobTime = 2, -- seconds for one float up and down
	Sway = 10, -- degrees the baby turns side to side
	TailCurl = 22, -- degrees each tail segment curls up at the most
	TailTime = 1.6, -- seconds for one curl up and back
	Distance = 200, -- studs from your camera eggs animate within (further ones keep still)
}
EggsConfig.PlaceSound = { Id = "rbxassetid://139990035476921", Volume = 0.8 } -- plays when your egg is placed
--[[
	How an egg hatches (on everyone's screen), like ClimbForAnimals: it shakes Cracks times, each with the crack
	sound: a quick jiggle tipped one random way (side to side or front and back) on its base, harder and with more
	jiggles each time (the 1st once, the 2nd twice...), the pauses between them getting shorter. Then it pops
	(puffs up and vanishes) as a few pieces of shell are knocked up and out, and the bee comes out.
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
	RevealDelay = 0.12, -- seconds after the pop until the bee comes out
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

-- Then the bee comes out with spinning rays behind it, big, hovering and facing its owner; then it flies to
-- them, shrinking back and fading out; its tool shows up in their backpack as it arrives (it's saved straight away).
EggsConfig.Reveal = {
	Sound = "rbxassetid://80854650043151", -- plays from the bee as it comes out
	SoundVolume = 1,
	Scale = 1.5, -- times its normal size while it hovers (back to normal by the time it reaches them)
	RiseTime = 0.35, -- seconds it takes to come up out of the egg
	Rise = 3, -- studs it rises
	FloatTime = 1.4, -- seconds it hovers facing its owner
	Bob = 0.25, -- studs it bobs while hovering
	FlyTime = 0.6, -- seconds it takes to fly to its owner (fading out on the way)
	Rays = {
		Image = "rbxassetid://105723734263505", -- the rays behind the HUD's health boost button
		Size = 7, -- studs
		Transparency = 0.35,
		Spin = 90, -- degrees per second
	},
}

-- Seconds from tapping Hatch until the bee's tool is in the backpack (the whole hatch and reveal).
function EggsConfig.RevealDuration(): number
	local reveal = EggsConfig.Reveal
	local hatch = EggsConfig.Hatch
	return EggsConfig.ShakeDuration() + hatch.PopTime + hatch.RevealDelay + reveal.RiseTime + reveal.FloatTime + reveal.FlyTime
end
-- Developer Product that finishes every growing egg at once (the Eggs frame's Grow All). 0 = not set up yet.
EggsConfig.GrowAllProductId = 0

-- Public Methods
-- Picks an egg (a bee id) from odds like { Bee1 = 50, Bee2 = 35 }. Weights don't need to add up to 100.
function EggsConfig.Roll(odds: { [string]: number }, random: Random?): string
	local total = 0
	for _, weight in odds do
		total += weight
	end
	local pick = (random or Random.new()):NextNumber() * total
	local last
	for eggId, weight in odds do
		last = eggId
		pick -= weight
		if pick <= 0 then
			return eggId
		end
	end
	return last
end

-- How long this egg takes to grow at its size (bigger ones longer, beesConfig.Size.HatchTime).
function EggsConfig.GrowTimeFor(eggId: string, weight: number?): number
	local egg = EggsConfig.Eggs[eggId]
	return if egg then egg.GrowTime * beesConfig.HatchMultiplier(weight) else 0
end

-- How big this egg is at a normal size: its model's box at ModelScale (as wide as its widest side, so it can
-- turn without poking out). Eggs without a model are Size.
local baseSizes = {}
function EggsConfig.BaseSize(eggId: string): Vector3
	if baseSizes[eggId] then
		return baseSizes[eggId]
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("Eggs") and assets.Eggs:FindFirstChild(eggId)
	if not template then
		return EggsConfig.Size -- not loaded yet: try again next time
	end
	local box = template:GetExtentsSize() * EggsConfig.ModelScale
	local width = math.max(box.X, box.Z)
	baseSizes[eggId] = Vector3.new(width, box.Y, width)
	return baseSizes[eggId]
end

-- How big it looks everywhere (on the ground, on a plot as placed, in your hand): its own size times its rolled
-- one (beesConfig.ShownScale).
function EggsConfig.ShownSize(eggId: string, weight: number?): Vector3
	return EggsConfig.BaseSize(eggId) * beesConfig.ShownScale(weight)
end

-- The sizes (beesConfig.Size, saved as Weight) of the eggs of this kind they hold, lightest first, from their saved Eggs
-- (counts) and EggWeights ([eggId] = { weight, ... }). Eggs from before weights count as 1. The server and
-- the Sell panel both use this order, so an egg's place in it says which egg it is.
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
