local AnimalSelectConfig = {}

--[[
	Walking up to one of your animals on your plot selects it: it stops there facing you, lights up with a
	highlight, and a panel slides in with its name, rarity and $/s, and Feed / Equip buttons. Equip puts it back in
	your hand (off your plot); Feed feeds it your Fruits bite by bite while it follows you (feedingConfig).
	The panel itself is in Studio (StarterGui.AnimalSelect.Panel): edit how it looks and where it sits there.
]]
AnimalSelectConfig.SelectRadius = 8 -- studs from you an animal gets selected (the nearest one)
AnimalSelectConfig.KeepRadius = 11 -- studs you can walk away before it's let go (a little more, so it doesn't flicker)
AnimalSelectConfig.CheckInterval = 0.1 -- seconds between looks for the nearest animal

AnimalSelectConfig.Highlight = {
	FillColor = Color3.fromRGB(255, 255, 255),
	FillTransparency = 0.85,
	OutlineColor = Color3.fromRGB(90, 230, 255),
	OutlineTransparency = 0,
}

AnimalSelectConfig.Panel = {
	SlideOffset = 40, -- pixels it slides in from the left
	ShowTime = 0.18, -- seconds to slide in (and fade in)
	HideTime = 0.12,
	NormalColor = Color3.fromRGB(198, 198, 226), -- its Mutation line when it has none ("Normal"; the others use their own colour)
	-- The Feed button while you're feeding (it says Stop): red, like the Equip button. Its own (green) colours
	-- are what it's made with in Studio.
	StopColors = {
		Gradient = ColorSequence.new(Color3.fromRGB(255, 92, 92), Color3.fromRGB(214, 30, 40)),
		Depth = Color3.fromRGB(140, 10, 20),
	},
}


return AnimalSelectConfig
