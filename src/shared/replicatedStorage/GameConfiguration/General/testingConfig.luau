--[[
	Temporary switches for testing. Turn them off (Enabled = false) before releasing.
]]
local TestingConfig = {}

-- An egg in their inventory every time they join (EggService, once their plot's loaded).
TestingConfig.EggOnJoin = {
	Enabled = true,
	StudioOnly = true, -- true: only in Studio playtests, never on live servers
	Egg = "Bunny", -- eggsConfig id: an animal ("Bunny"), or animal:mutation ("Bunny:Gold")
	Amount = 1,
	Weight = nil, -- its size (animalsConfig.Size); nil = rolled like a boss drop
}

return TestingConfig
