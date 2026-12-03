local BoostDisplayConfig = {}

--[[
	Active boosts, bottom right of the screen (StarterGui.Hud.Boosts, made in Studio, beside the Friend Boost's style):
	one entry per running boost, copied from Hud.Boosts.BoostTemplate: its Icon, its Multiplier on the icon's corner
	("x3") and its Timer ("4:59": until it next drops). BoostDisplayController shows them.

	Each boost here reads two player attributes the server keeps: Until (unix time it next drops, like
	GetServerTimeNow; nil = not running) and Multiplier (optional; nil shows Default). Add an entry for a new boost.
	Permanent: it also shows while its Multiplier attribute is above 1 with no Until, with no timer (bought for good).
	Always: it never hides; with nothing running it shows x1 (no timer).
	Buy: tapping it prompts this purchase ("FruitBoost": the player's next Fruit Boost level, TreeController).
]]
BoostDisplayConfig.Boosts = {
	{
		Name = "FruitBoost",
		Icon = "rbxassetid://72684427252832", -- an apple with the green upgrade arrow (assets/vfx/boost-icons/FruitBoostUpgrade.png)
		Until = "FruitBoostUntil",
		Multiplier = "FruitBoostMultiplier",
		Default = 2,
		Permanent = true, -- the Fruit Boost levels are for good; the timer only shows for old timed time left
		Always = true,
		Buy = "FruitBoost",
	},
}
BoostDisplayConfig.PressScale = 0.9 -- an entry you can tap squashes to this, then springs back
BoostDisplayConfig.PressTime = 0.15
BoostDisplayConfig.UpdateInterval = 0.25 -- seconds between timer updates
BoostDisplayConfig.NoTimerAspect = 2 -- an entry's width/height with no timer (its icon and the big "x32"), so it sits in the corner
BoostDisplayConfig.PopTime = 0.25 -- seconds an entry takes to pop in
-- When a boost they already show goes up (bought: a bigger multiplier, or more time), its entry swells to this and
-- springs back, so they see it took.
BoostDisplayConfig.UpdatePop = { Scale = 1.3, Time = 0.4 }

return BoostDisplayConfig
