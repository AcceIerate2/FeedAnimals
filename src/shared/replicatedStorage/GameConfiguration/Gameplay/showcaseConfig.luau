local ShowcaseConfig = {}

--[[
	Showcase pads: a weapon floating over a glowing pad in the world (workspace.Showcases), with its price, name
	and damage on a sign above it and a prompt to buy it. Animated in code on each player's screen
	(ShowcaseController).
	Pad: the pad's model in workspace.Showcases. It needs a Display part (where the weapon floats, holding the Buy
	ProximityPrompt), a Rays part (the Sunrays BillboardGui glowing behind the weapon) and a Sign part with the Info
	BillboardGui. Their look (sizes, colours, the sunrays image) is set on the pad in Studio.
	Weapon: the weaponsConfig Id it shows and sells. Its price, name and damage come from weaponsConfig.
	Scale: how much bigger than in your hand the floating weapon is.
]]
ShowcaseConfig.Showcases = {
	{ Pad = "GoldenTrident", Weapon = "GoldenTrident", Scale = 2.2 },
}

-- How the floating weapon moves.
ShowcaseConfig.Float = {
	Spin = 45, -- degrees per second it turns round
	Tilt = 25, -- degrees it leans over, like it's being shown off
	BobHeight = 0.5, -- studs it rises and falls
	BobTime = 2.5, -- seconds for one rise and fall
}

-- The sunrays glowing behind it.
ShowcaseConfig.Rays = {
	Spin = 25, -- degrees per second they turn
	Pulse = 0.2, -- how much they brighten and fade (0 = steady)
	PulseTime = 1.6, -- seconds for one brighten and fade
	RainbowTime = 6, -- seconds to cycle through the rainbow (weaponsConfig.Rainbow); 0 = keep the colour set in Studio
}

-- The sign: the damage number's rainbow scrolls along it.
ShowcaseConfig.Sign = {
	RainbowScroll = 0.4, -- times per second the rainbow scrolls across the number
}

-- The Buy prompt's text, before and after they own it (owning it, the prompt equips it instead).
ShowcaseConfig.Prompt = {
	Buy = "Buy",
	Equip = "Equip",
	Equipped = "Equipped",
}

return ShowcaseConfig
