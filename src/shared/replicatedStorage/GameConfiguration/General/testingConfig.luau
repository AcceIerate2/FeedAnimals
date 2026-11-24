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

-- Animals in their inventory every time they join (EggService, once their plot's loaded): Amount different kinds
-- (animal and mutation), picked at random, each its own rolled size.
TestingConfig.AnimalsOnJoin = {
	Enabled = true,
	StudioOnly = true, -- true: only in Studio playtests, never on live servers
	Amount = 75,
}

return TestingConfig
