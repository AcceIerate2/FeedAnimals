local FreeGiftConfig = {}

--[[
	The Free Fruits panel (StarterGui.Panels.FreeFruits, opened by walking onto workspace.Stands.FreeFruitsPad):
	once a player, for members of the group (FreeGiftService checks it).
	Being in the group is the only thing checked. Liking and favoriting are only asked for and never change what
	they get (a like can't be checked).
]]
FreeGiftConfig.Fruits = 500 -- what they get (the panel's big number follows it)
FreeGiftConfig.GroupId = 237501717 -- Animal Egg Studio: has to be open to join, or they wait to be accepted

FreeGiftConfig.Cooldown = 1.5 -- seconds between one player's checks on the server
FreeGiftConfig.JoinChecks = { 2, 3, 5 } -- seconds to wait before each check after they join from the prompt (over Cooldown): Roblox can be slow to show it

FreeGiftConfig.RayTime = 14 -- seconds a turn of the rays behind the fruit takes (panel and pad)
FreeGiftConfig.Pad = {
	Name = "FreeFruitsPad", -- in workspace.Stands
}
-- Once they've claimed, on their screen: the pad's second line and the panel's button say so.
FreeGiftConfig.Claimed = {
	Text = "Claimed!",
	PadColor = Color3.fromRGB(90, 255, 80), -- the pad's line
	Button = ColorSequence.new(Color3.fromRGB(150, 154, 166), Color3.fromRGB(92, 96, 108)), -- the greyed-out button
	ButtonDepth = Color3.fromRGB(58, 61, 70), -- and its bottom edge
}

return FreeGiftConfig
