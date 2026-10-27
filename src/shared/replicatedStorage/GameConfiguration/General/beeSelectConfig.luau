local BeeSelectConfig = {}

--[[
	Walking up to one of your bees on your plot selects it: it stops and hovers there facing you, lights up with a
	highlight, and a panel slides in with its name, rarity and $/s, and Feed / Equip buttons. Equip puts it back in
	your hand (off your plot); Feed is coming later.
	The panel itself is in Studio (StarterGui.BeeSelect.Panel): edit how it looks and where it sits there.
]]
BeeSelectConfig.SelectRadius = 8 -- studs from you a bee gets selected (the nearest one)
BeeSelectConfig.KeepRadius = 11 -- studs you can walk away before it's let go (a little more, so it doesn't flicker)
BeeSelectConfig.CheckInterval = 0.1 -- seconds between looks for the nearest bee

BeeSelectConfig.Highlight = {
	FillColor = Color3.fromRGB(255, 255, 255),
	FillTransparency = 0.85,
	OutlineColor = Color3.fromRGB(90, 230, 255),
	OutlineTransparency = 0,
}

BeeSelectConfig.Panel = {
	SlideOffset = 40, -- pixels it slides in from the left
	ShowTime = 0.18, -- seconds to slide in (and fade in)
	HideTime = 0.12,
}

BeeSelectConfig.FeedComingSoon = true -- Feed shows "Feeding is coming soon!" until it's made

return BeeSelectConfig
