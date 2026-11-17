local AnimalEffectsConfig = {}

-- The "+$5" rising off each animal on your plot as it earns.
AnimalEffectsConfig.EarnedPopup = {
	Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
	Color = Color3.fromRGB(105, 255, 38),
	Size = UDim2.fromScale(4, 1.5), -- studs
	Rise = 0, -- studs above the animal it ends up
	Duration = 0.9, -- seconds it takes to fade out
	RiseTime = 1.6, -- seconds it takes to rise (slower than the fade, so it's still drifting up as it goes)
	-- How it fades over Duration: Out = fading from the moment it appears (In would hold it solid till the end).
	FadeStyle = Enum.EasingStyle.Quad,
	FadeDirection = Enum.EasingDirection.Out,
	Outline = 0.06, -- scaled to the popup's size
	MaxDistance = 40,
}

-- Over each animal on a plot: its name, its rarity (in the rarity's colour) and its "$5/s", top to bottom.
AnimalEffectsConfig.InfoLabel = {
	Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
	Size = UDim2.fromScale(5, 2.6), -- studs, all three lines together
	Lines = { Name = 0.4, Rarity = 0.3, Income = 0.3 }, -- each line's share of that height
	NameColor = Color3.fromRGB(255, 255, 255),
	IncomeColor = Color3.fromRGB(105, 255, 38),
	Outline = 0.08, -- scaled to each line's size
	MaxDistance = 60,
}

-- Each animal on a plot loops this sound (an animal noise), only heard up close: full volume within
-- FullVolumeDistance studs, fading out to silent at MaxDistance. An Id of "" is silent.
AnimalEffectsConfig.PlotSound = {
	Id = "",
	Volume = 0.3,
	FullVolumeDistance = 20,
	MaxDistance = 100,
}

-- The "$1.2K / Collect" label over each plot's cash button.
AnimalEffectsConfig.CashButtonLabel = {
	Font = Font.new("rbxassetid://12187373327", Enum.FontWeight.Heavy), -- same as the plot overhead
	AmountColor = Color3.fromRGB(136, 255, 0),
	Size = UDim2.fromScale(8, 4), -- studs
	Height = 4.5, -- studs above the button
	Outline = 0.05, -- scaled to each line's size
}

-- The cash button snapping to a darker shade of its colour when its cash is collected, then straight back.
AnimalEffectsConfig.CollectEffect = {
	Darken = 0.35, -- how much darker (0 = same, 1 = black)
	Time = 0.15, -- seconds it stays dark
}

return AnimalEffectsConfig
