--[[
	Temporary switches for testing. Turn them off (Enabled = false) before releasing.
]]
local TestingConfig = {}

-- An egg in their inventory every time they join (EggService, once their plot's loaded).
TestingConfig.EggOnJoin = {
	Enabled = false,
	StudioOnly = true, -- true: only in Studio playtests, never on live servers
	Egg = "Mix", -- eggsConfig id: an animal ("Bunny"), or animal:mutation ("Bunny:Gold"); "Mix": Amount different random kinds
	Amount = 75,
	Weight = nil, -- its size (animalsConfig.Size); nil = rolled like a boss drop
}

-- Animals in their inventory every time they join (EggService, once their plot's loaded), each its own rolled size.
TestingConfig.AnimalsOnJoin = {
	Enabled = true,
	StudioOnly = true, -- true: only in Studio playtests, never on live servers
	-- true: one of EVERY animal (exclusives and shop-only ones included), as Mutation.
	-- false: Amount random kinds (animal and mutation picked together, so some animals may not come up).
	EveryAnimal = true,
	Mutation = "Normal", -- for EveryAnimal: "Normal", "Gold", "Toxic", "Ruby", "Diamond", or "Random" (each rolled)
	Amount = 76,
}

return TestingConfig
