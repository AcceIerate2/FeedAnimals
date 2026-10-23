-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-->
local functions = {
	OpenBees = function()
		knit.GetController("SideFrameController"):Open("Bees")
	end,

	OpenEggs = function()
		knit.GetController("SideFrameController"):Open("Eggs")
	end,

	CloseSideFrame = function()
		knit.GetController("SideFrameController"):Close()
	end,

	OpenShopSection = function(button)
		knit.GetController("ShopController"):OpenSection(button:GetAttribute("ShopSection"))
	end,

	ShopBuy = function(button)
		knit.GetController("ShopController"):Buy(button:GetAttribute("OfferId"))
	end,

	UpgradePlot = function()
		knit.GetController("PlotController"):RequestUpgrade()
	end,

	RobuxUpgradePlot = function()
		knit.GetController("PlotController"):RequestRobuxUpgrade()
	end,

	UpgradeDamage = function()
		knit.GetController("StatUpgradeController"):Upgrade("Damage")
	end,

	UpgradeSpeed = function()
		knit.GetController("StatUpgradeController"):Upgrade("Speed")
	end,

	ToggleSlowMode = function()
		knit.GetController("SlowModeController"):Toggle()
	end,
}

return function(button)
	if not button then
		return
	end

	local actionType = TypeCheck.Instance(button) and button:GetAttribute("Action") or button
	if not TypeCheck.string(actionType) then
		return
	end

	local functionToCall = functions[actionType]
	if typeof(functionToCall) ~= "function" then
		return
	end

	functionToCall(button)
end
