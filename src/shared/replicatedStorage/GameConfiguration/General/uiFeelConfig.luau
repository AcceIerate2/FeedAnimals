local UiFeelConfig = {}

--[[
	How the menus react. Times are in seconds; 0 snaps straight there (no tween).
]]

-- Every animated button (the GuiButton tag): a little bigger while hovered, a little smaller while held.
UiFeelConfig.Buttons = {
	HoverScale = 1.04,
	HoldScale = 0.97,
	Time = 0.1,
}

-- Panels (Shop, Index, Sell...): they slide up into the middle of the screen.
UiFeelConfig.Panels = {
	Time = 0.15,
	Blur = 20, -- background blur while one is open (0 = none)
	ZoomCamera = true, -- narrows the camera's field of view while one is open
	Sound = true, -- plays SoundService.src.Sfx.UI.Panel whenever one opens and PanelClose whenever one closes
	TouchPartSound = nil, -- an extra Sfx.UI sound when walking onto a stand opens its panel (not Panel: that plays anyway)
	-- A panel's own opening sound, played instead of Panel (by panel name). Id: "rbxassetid://..."; nil = the usual one.
	OpenSounds = {
		Shop = { Id = "rbxassetid://127488139302452" :: string?, Volume = 1.5 }, -- loud enough for phone speakers
	},
}

-- The Animals and Eggs side frames, and the HUD buttons that make way for them.
UiFeelConfig.SideFrames = {
	Time = 0.3,
	Sound = false, -- true plays the open/close whoosh (Sfx.UI.SideFrameOpen / SideFrameClose)
	-- Their list's scrollbar is this share of the list's width (never under MinScrollBar pixels), so it's slim on
	-- any screen (a ScrollingFrame's bar can only be set in pixels, so SideFrameController sizes it).
	ScrollBar = 0.012,
	MinScrollBar = 2,
	CardGap = 0.03, -- the gap between their cards, as a share of the list's width
}

-- The health bar at the bottom left.
UiFeelConfig.HealthBar = {
	Time = 0.2,
}

-- The Slow Mode toggle (the knob springs across, the colours fade over Time).
UiFeelConfig.Toggles = {
	Time = 0.18,
}

-- The red badges in the top right of HUD buttons (a frame named Badge, e.g. Index's count): while one shows, every
-- Interval seconds it pops up and gives a little shake, to catch the eye.
UiFeelConfig.HudBadge = {
	Interval = 4, -- seconds between nudges
	PopScale = 1.25, -- it swells to this...
	ShakeAngle = 14, -- ...and rocks this many degrees each way...
	Shakes = 3, -- ...this many times...
	Time = 0.5, -- ...over this many seconds, then settles
}

-- Getting hurt: a red glow round the screen's edges (StarterGui.DamageFlash.Vignette) flashes in and fades out.
-- Stronger the bigger the hit (Share of their max health for the full flash), never weaker than Min, so even a
-- small hit on lots of health shows.
UiFeelConfig.DamageFlash = {
	Min = 0.35, -- how strong the smallest hit's flash is (0-1)
	Max = 0.85, -- how strong the biggest is
	Share = 0.15, -- a hit taking this share of their max health (or more) flashes at Max
	FlashTime = 0.06, -- seconds it takes to come in...
	FadeTime = 0.6, -- ...and to fade back out
}
return UiFeelConfig
