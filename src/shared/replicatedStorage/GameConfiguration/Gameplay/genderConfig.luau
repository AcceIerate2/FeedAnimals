local GenderConfig = {}

--[[
	Every animal is male or female: rolled as they get it (AnimalService:GiveAnimal) and saved with it as Gender.
	Animals from before genders get theirs the next time their owner joins, and keep it.
	Pointing at an animal on a plot (a tap on touch screens) outlines it in its gender's colour, with its symbol
	and weight over it (GenderHoverController; the label's look is ReplicatedStorage.Assets.Vfx.GenderHover).
]]
GenderConfig.FemaleChance = 0.5 -- the rest are male

GenderConfig.Genders = {
	Male = { Color = Color3.fromRGB(40, 160, 255), Image = "rbxassetid://130444153521497" },
	Female = { Color = Color3.fromRGB(255, 75, 175), Image = "rbxassetid://106618035281409" },
}

GenderConfig.Highlight = {
	FillTransparency = 1, -- only the outline
	OutlineTransparency = 0.25,
}

GenderConfig.Label = {
	Template = "GenderHover", -- in ReplicatedStorage.Assets.Vfx
	HeightShare = 0.45, -- its height, as a share of the animal's
	MinStuds = 1.2,
	MaxStuds = 12,
	MinPixels = 44, -- added on top, so it still reads on tiny or far away animals
	Aspect = 1.8, -- how much wider than tall (room for "12,345Kg")
}

GenderConfig.Hover = {
	CheckInterval = 0.05, -- seconds between looks at what's under the pointer
	MaxDistance = 250, -- studs from the camera
	TouchTime = 0, -- touch screens: seconds a tapped animal's shows (0 = until they tap somewhere else, or it again)
}

-- Public Methods
-- roll: 0 to 1 (a random one without).
function GenderConfig.Roll(roll: number?): string
	return if (roll or math.random()) < GenderConfig.FemaleChance then "Female" else "Male"
end

function GenderConfig.IsValid(gender: any): boolean
	return typeof(gender) == "string" and GenderConfig.Genders[gender] ~= nil
end

return GenderConfig
