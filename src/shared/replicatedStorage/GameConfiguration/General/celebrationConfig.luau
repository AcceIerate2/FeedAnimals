local CelebrationConfig = {}

--[[
	Big moments made to feel big (CelebrationController):
	- CenterPopup: a big "+$1.2K" in the middle of the screen when you earn cash (not passive income). It pops in,
	  drifts up a little and fades.
	- Confetti: paper bursting up from the bottom corners of the screen with a party sound, when you hatch an
	  animal or feed one till it's full.
	Sizes are shares of the screen's height, so it looks the same on a phone and a PC.
]]
CelebrationConfig.CenterPopup = {
	Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
	Position = UDim2.fromScale(0.5, 0.36), -- its middle
	Height = 0.11, -- share of the screen's height
	LaneGap = 1.05, -- times Height between lanes (cash on top, "+120 Fruits" under it when both come at once)
	Outline = 0.07, -- times its height
	PopTime = 0.25, -- seconds to pop in
	Hold = 0.55, -- seconds it stays before fading
	FadeTime = 0.35,
	Rise = 0.05, -- share of the screen's height it drifts up over its life
}

CelebrationConfig.Confetti = {
	Count = 70, -- pieces per burst (half from each bottom corner)
	Colors = {
		Color3.fromRGB(255, 70, 90),
		Color3.fromRGB(255, 200, 40),
		Color3.fromRGB(90, 230, 90),
		Color3.fromRGB(60, 180, 255),
		Color3.fromRGB(190, 110, 255),
		Color3.fromRGB(255, 140, 220),
	},
	Size = Vector2.new(0.014, 0.024), -- each piece, shares of the screen's height
	Speed = NumberRange.new(1.1, 1.7), -- screen heights a second they shoot out at
	Spread = 22, -- degrees either side of their aim (up and in from the corner)
	Gravity = 1.9, -- screen heights a second, every second
	Drag = 0.9, -- how much speed they keep each second (lower = they float down sooner)
	Life = NumberRange.new(1.6, 2.4), -- seconds; they fade out over the last third
	Sound = "General/Confetti", -- under SoundService.src.Sfx
}

return CelebrationConfig
