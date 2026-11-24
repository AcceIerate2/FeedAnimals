local BoostDisplayConfig = {}

--[[
	Active boosts, bottom right of the screen (StarterGui.Hud.Boosts, made in Studio, beside the Friend Boost's style):
	one entry per running boost, copied from Hud.Boosts.BoostTemplate: its Icon, its Multiplier on the icon's corner
	("x3") and its Timer ("4:59": until it next drops). BoostDisplayController shows them.

	Each boost here reads two player attributes the server keeps: Until (unix time it next drops, like
	GetServerTimeNow; nil = not running) and Multiplier (optional; nil shows Default). Add an entry for a new boost.
]]
BoostDisplayConfig.Boosts = {
	{
		Name = "FruitBoost",
		Icon = "rbxassetid://129268479289721", -- an apple with a lightning bolt (assets/vfx/boost-icons/FruitBoost.png)
		Until = "FruitBoostUntil",
		Multiplier = "FruitBoostMultiplier",
		Default = 2,
	},
}
BoostDisplayConfig.UpdateInterval = 0.25 -- seconds between timer updates
BoostDisplayConfig.PopTime = 0.25 -- seconds an entry takes to pop in

return BoostDisplayConfig
