local HotbarConfig = {}

-- Match the inventory's phone layout; larger touchscreens keep the desktop alignment.
HotbarConfig.MobileTopbarMaxShortSide = 500

--[[
	How the game's tools look in the hotbar (Satchel). Weapons show the tool itself in 3D instead of a picture.
	Animals and eggs are text only: their name in the middle in their rarity colour, and
	under it an animal's "$5/s" and its kg (an egg just its kg); both show name, rarity and kg as the hover tooltip.
]]

-- Weapons: framed by ViewportFraming (broadest side, long side leaning diagonally).
HotbarConfig.ToolPreview = {
	FieldOfView = 30,
	Padding = 1.05, -- room around it (1 = its long side just fits)
	Tilt = 35, -- degrees its long side leans off upright
	Turn = 0.75, -- how far the camera turns off looking straight at its broadest side
}

-- The text on animal and egg slots, in the same style as Satchel's own (its slot numbers and names): the same font,
-- a fixed size so every slot matches, and its soft half-see-through stroke. The top of the slot is left clear
-- for its number; shares are of the slot's height.
HotbarConfig.Label = {
	Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	NameSize = 13, -- text size (pixels); a long name wraps onto a second line
	IncomeSize = 12,
	WeightSize = 11,
	NameArea = { Top = 0.26, Bottom = 0.6 }, -- the name is centred in here, under the slot number
	IncomeArea = { Top = 0.6, Bottom = 0.79 },
	WeightArea = { Top = 0.79, Bottom = 0.97 },
	StrokeTransparency = 0.5, -- like Satchel's text
	IncomeColor = Color3.fromRGB(105, 255, 38), -- an animal's "$5/s"
	WeightColor = Color3.fromRGB(235, 235, 235), -- an animal's "1.24 kg"
}

-- The little hint just above the hotbar while an egg or animal is in your hand (StarterGui.Hud.PlaceHint; it's in
-- the Hud, so the opened inventory covers it). Text per how they're playing; no text: not shown.
HotbarConfig.PlaceHint = {
	Text = {
		Touch = "Drag To Move, Tap To Place", -- only phones need telling (a click or R2 places straight away)
	},
	Gap = 0.02, -- above the hotbar's top (share of the screen's height)
	FadeTime = 0.2,
}

-- Putting an egg or animal down on a touch screen: dragging a finger across the world moves its see-through preview
-- under the finger (once it's gone StartPixels, so a tap never moves it), and a tap places it right where it's tapped.
HotbarConfig.TouchDrag = {
	StartPixels = 10,
}

return HotbarConfig
