local ZoneSignConfig = {}

--[[
	The Safe Zone sign at the top right of the HUD (Hud.SafeZone.Board). When you walk into the PvP area
	(zonesConfig.Pvp) the text "PVP Zone" pops up in the middle of the screen and flies into the sign's text,
	and the sign turns red as it lands; walking out does the same with "Safe Zone" (back to its own colours).
	Each way plays its own sound.
	Sound: a path under SoundService.src.Sfx (like "UI/Whoosh"), or an asset id ("rbxassetid://123").
]]
ZoneSignConfig.Safe = {
	Text = "Safe Zone",
	Sound = "NotificationSounds/Generic",
	-- Its colours are whatever the board has in Studio.
}

ZoneSignConfig.Pvp = {
	Text = "PVP Zone",
	Sound = "General/Thud",
	Gradient = ColorSequence.new(Color3.fromRGB(255, 96, 96), Color3.fromRGB(196, 28, 28)), -- the board's face
	Depth = Color3.fromRGB(110, 16, 16), -- its 3D edge
}

ZoneSignConfig.PopScale = 1.6 -- how much bigger than the sign's text it is in the middle of the screen
ZoneSignConfig.PopHeight = 0.35 -- where in the middle it pops (0 = top of the screen, 1 = bottom)
ZoneSignConfig.PopTime = 0.2 -- seconds it takes to pop in
ZoneSignConfig.HoldTime = 0.6 -- seconds it stays in the middle
ZoneSignConfig.FlyTime = 0.35 -- seconds it takes to fly into the sign
ZoneSignConfig.CheckInterval = 0.15 -- seconds between checks of whether you're in the PvP area

return ZoneSignConfig
