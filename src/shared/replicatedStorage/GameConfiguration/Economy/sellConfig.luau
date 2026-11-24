-- Config
local animalsConfig = require(script.Parent.Parent.Gameplay.animalsConfig)
local eggsConfig = require(script.Parent.Parent.Gameplay.eggsConfig)

local SellConfig = {}

--[[
	The Sell stand: players sell what's in their hotbar, animals that aren't out on their plot and eggs that
	aren't planted. An animal sells for its SellValue (animalsConfig) times its weight's and mutation's
	multipliers, an egg for EggShare of that (its animal's at the egg's weight and mutation). Mystery eggs (paid for,
	and worth anything until they hatch) can't be sold.
]]
SellConfig.EggShare = 0.5
-- The Sell panel's "Total Value": it counts up or down to the new total as you pick cards.
SellConfig.TotalDisplay = {
	CountTime = 0.12, -- seconds it takes to count to the new total
}

SellConfig.StandDistance = 40 -- studs from the stand's Hitbox a player can sell from (stops selling from anywhere)

-- Public Methods
-- baseWeight: its size before feeding, if it's been fed (feeding growth counts one for one, like its income).
function SellConfig.AnimalValue(animalId: string, weight: number?, mutation: string?, baseWeight: number?): number
	local animal = animalsConfig.Animals[animalId]
	if not animal then
		return 0
	end
	local mutationMultiplier = animalsConfig.Mutations[animalsConfig.MutationOf(mutation)].Multiplier
	return math.floor(animal.SellValue * animalsConfig.GrownMultiplier(weight, baseWeight) * mutationMultiplier)
end

function SellConfig.EggValue(eggId: string, weight: number?): number
	local egg = eggsConfig.Eggs[eggId]
	return if egg and egg.Animal then math.floor(SellConfig.AnimalValue(egg.Animal, weight, egg.Mutation) * SellConfig.EggShare) else 0
end

return SellConfig
