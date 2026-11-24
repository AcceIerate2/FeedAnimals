local UpgradeAlertConfig = {}

--[[
	A "!" over your own plot's Tree Upgrade and Plot Upgrade signs whenever you can afford the next upgrade,
	gently bobbing (UpgradeAlertController). Only you see yours. (It replaced the plot sign's old AffordBadge.)
	Signs: the sign models in each plot, and how to tell the next upgrade's cost for each.
]]
UpgradeAlertConfig.Image = "rbxassetid://107772346482200" -- the red "!" (vector pack: Exclamation Mark Outline)
UpgradeAlertConfig.Size = 1.8 -- studs tall (and wide): all scale, so it's in proportion to the sign at any distance
UpgradeAlertConfig.Gap = 0.6 -- studs between the sign's top and the "!"
UpgradeAlertConfig.Bob = { Height = 0.3, Time = 0.9 } -- studs up and down, seconds each way
UpgradeAlertConfig.MaxDistance = 150 -- studs
UpgradeAlertConfig.CheckInterval = 0.5 -- seconds between checks (cash changes all the time)

return UpgradeAlertConfig
