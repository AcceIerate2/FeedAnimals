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
return UiFeelConfig
