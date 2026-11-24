local UpgradePanelConfig = {}

--[[
	The Upgrade panel's look (StatUpgradeController; the rows are made in Studio), laid out like the user's drawing,
	two cards to a screen: a boxed picture with "LVL 1 > LVL 2" under it, the stat's name over what it does (Subtitles),
	a box for now ▶ a box for next, and the Robux button over the cash one. Every card is styled like Damage: see-through
	black with a thin slate outline, a half see-through picture slot in the stat's own colour (orange, sky, pink, lilac),
	barely-white number boxes edged in black, white titles. No felt colours, gold edges or rays.
	The cash button: green = press it, grey-blue with a pink price = not enough cash yet, gold = maxed (on its own in
	the middle). Locked (Health at its Health Limit): the card's lock overlay shows over it, made in Studio and named
	after the stat to upgrade first ("MaxHealthShadow"); tap it to be taken there.
	The list's canvas, cards and gaps are all Scale in Studio (no script sizes them): never save pixel sizes there.
]]
UpgradePanelConfig.Subtitles = {
	Damage = "Hit bosses harder!",
	Speed = "Run faster!",
	Health = "Survive more hits!",
	MaxHealth = "Lets Health go higher!",
}
UpgradePanelConfig.NextLevelColor = Color3.fromRGB(255, 240, 110) -- the "LVL 2" of "LVL 1 > LVL 2"

-- The button in each state: its colours, the 3D edge under it and its words' colour.
UpgradePanelConfig.Buttons = {
	Ready = { Top = Color3.fromRGB(174, 255, 72), Bottom = Color3.fromRGB(52, 220, 12), Depth = Color3.fromRGB(27, 136, 1), Text = Color3.new(1, 1, 1) },
	Poor = { Top = Color3.fromRGB(128, 136, 162), Bottom = Color3.fromRGB(96, 103, 128), Depth = Color3.fromRGB(62, 67, 86), Text = Color3.fromRGB(255, 175, 180) },
	Maxed = { Top = Color3.fromRGB(255, 226, 110), Bottom = Color3.fromRGB(225, 145, 20), Depth = Color3.fromRGB(125, 72, 5), Text = Color3.new(1, 1, 1) },
}

-- Levelling one up, kept subtle: its picture nudges up a touch and settles (no bounce), the new number fades from
-- NumberTint back to its own colour, and a faint sheen fades off the card. Nothing flies out.
UpgradePanelConfig.Juice = {
	IconPop = 1.07,
	PopTime = 0.25,
	NumberTint = Color3.fromRGB(235, 255, 225),
	NumberTime = 0.45,
	FlashTransparency = 0.94,
	FlashTime = 0.35,
}
UpgradePanelConfig.LockTapSlop = 14 -- pixels a press on a lock can move and still be a tap (further = scrolling)
-- Tapping a lock scrolls to the card to upgrade first, which flashes Flashes times as its picture pops.
UpgradePanelConfig.Focus = {
	ScrollTime = 0.3,
	Flashes = 3,
	FlashTime = 0.18,
	FlashTransparency = 0.55,
	IconPop = 1.3,
}
UpgradePanelConfig.RobuxPendingTime = 10 -- seconds at most a stat's Robux button waits for the level just bought
UpgradePanelConfig.Refresh = 0.5 -- seconds between checks while it's open (the tutorial's free upgrade)

return UpgradePanelConfig
