local AnimalSelectConfig = {}

--[[
	Walking into one of your animals on your plot (touching it) selects it: it stops there facing you, lights up with a
	highlight, and a panel slides in with its name, rarity (and mutation), $/s and kg, a fullness bar, and Equip / Feed
	buttons. Equip puts it back in your hand (off your plot); Feed feeds it your Fruits bite by bite while it follows
	you (feedingConfig). The X closes it. Distances are from the animal's body (its box), so big ones work the same.
	The panel itself is in Studio (StarterGui.AnimalSelect.Holder.Panel): edit how it looks and where it sits there.
]]
AnimalSelectConfig.TouchDistance = 1.5 -- studs between you (your middle) and its body that count as touching it
AnimalSelectConfig.KeepDistance = 5 -- studs from its body you can walk away before it's let go (more, so it doesn't flicker)
AnimalSelectConfig.CheckInterval = 0.1 -- seconds between looks for the nearest animal

-- The Pets menu cards (StarterGui.SideFrames.Animals, AnimalController): the box behind each animal's picture is its
-- rarity colour, TopLighten of the way to white at the top and BottomDarken of the way to black at the bottom.
AnimalSelectConfig.Card = {
	TopLighten = 0.35,
	BottomDarken = 0.1,
	CommonColor = Color3.fromRGB(175, 180, 190), -- Commons (their rarity colour is white) get a soft grey
}

AnimalSelectConfig.Highlight = {
	FillColor = Color3.fromRGB(255, 255, 255),
	FillTransparency = 0.85,
	OutlineColor = Color3.fromRGB(255, 255, 255),
	OutlineTransparency = 0,
}

AnimalSelectConfig.Panel = {
	SlideOffset = 40, -- pixels it slides in from the left
	ShowTime = 0.18, -- seconds to slide in (and fade in)
	HideTime = 0.12,
	-- The Feed button while you're feeding (it says Stop): red. Its own (green) colours
	-- are what it's made with in Studio.
	StopColors = {
		Gradient = ColorSequence.new(Color3.fromRGB(255, 92, 92), Color3.fromRGB(214, 30, 40)),
		Depth = Color3.fromRGB(140, 10, 20),
	},
}

-- The panel's feeding info (Panel.FeedBar and Panel.Status): how full it is, and what's going on in a few words
-- ("Eating! Full In 5s", "Needs 87 Fruits", "Out Of Fruits!", "Fully Fed!").
AnimalSelectConfig.FeedInfo = {
	BarTime = 0.2, -- seconds the bar takes to slide to each new fullness
	-- The bar's fill: green while it's growing, gold once it's fully fed.
	GrowingGradient = ColorSequence.new(Color3.fromRGB(145, 255, 73), Color3.fromRGB(30, 194, 12)),
	FullGradient = ColorSequence.new(Color3.fromRGB(255, 226, 84), Color3.fromRGB(240, 150, 10)),
	ShineTime = 1.1, -- seconds for the highlight to sweep across the fill while it's eating
	GrowColor = Color3.fromRGB(105, 255, 38), -- numbers in the status line
	FullColor = Color3.fromRGB(255, 205, 50), -- "Fully Fed!"
	EatColor = Color3.fromRGB(255, 226, 84), -- "Eating!"
	WarnColor = Color3.fromRGB(255, 92, 92), -- "Out Of Fruits!"
}

return AnimalSelectConfig
