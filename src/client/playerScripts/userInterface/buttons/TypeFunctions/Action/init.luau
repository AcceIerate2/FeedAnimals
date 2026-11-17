-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-->
local functions = {
	OpenAnimals = function()
		knit.GetController("SideFrameController"):Open("Animals")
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

	UpgradeTree = function()
		knit.GetController("TreeController"):RequestUpgrade()
	end,

	RobuxUpgradeTree = function()
		knit.GetController("TreeController"):RequestRobuxUpgrade()
	end,

	StopWatering = function()
		knit.GetController("WateringController"):Stop()
	end,

	ClaimWateringBoost = function(button)
		knit.GetController("WateringController"):ClaimBoost(button)
	end,

	ClaimOfflineFruits = function()
		knit.GetController("OfflineFruitsController"):Claim()
	end,

	DoubleOfflineFruits = function()
		knit.GetController("OfflineFruitsController"):Double()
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

	UpgradeHealth = function()
		knit.GetController("StatUpgradeController"):Upgrade("Health")
	end,

	UpgradeMaxHealth = function()
		knit.GetController("StatUpgradeController"):Upgrade("MaxHealth")
	end,

	UpgradeMaxCarry = function()
		knit.GetController("StatUpgradeController"):Upgrade("MaxCarry")
	end,

	SkipTutorial = function()
		knit.GetController("TutorialController"):Skip()
	end,

	ToggleSlowMode = function()
		knit.GetController("SlowModeController"):Toggle()
	end,

	BuyWeaponCash = function(button)
		knit.GetController("WeaponController"):Buy(button:GetAttribute("WeaponId"))
	end,

	BuyWeaponRobux = function(button)
		knit.GetController("WeaponController"):BuyWithRobux(button:GetAttribute("WeaponId"))
	end,

	EquipWeapon = function(button)
		knit.GetController("WeaponController"):Equip(button:GetAttribute("WeaponId"))
	end,
	OpenEgg = function(button)
		knit.GetController("EggController"):Hatch(button:GetAttribute("EggUid"))
	end,

	GrowAllEggs = function()
		knit.GetController("EggController"):GrowAll()
	end,

	ToggleAnimal = function(button)
		knit.GetController("AnimalController"):Toggle(button:GetAttribute("AnimalUid"))
	end,

	EquipBestAnimals = function()
		knit.GetController("AnimalController"):EquipBest()
	end,

	EquipAnimal = function()
		knit.GetController("AnimalSelectController"):Equip()
	end,

	FeedAnimal = function()
		knit.GetController("AnimalSelectController"):Feed()
	end,

	CloseAnimalPanel = function()
		knit.GetController("AnimalSelectController"):Close()
	end,

	SellSelected = function()
		knit.GetController("SellController"):SellSelected()
	end,

	ToggleSellCard = function(button)
		knit.GetController("SellController"):ToggleCard(button.Name)
	end,

	IndexSelect = function(button)
		knit.GetController("IndexController"):Select(button:GetAttribute("AnimalId"))
	end,

	IndexClaim = function()
		knit.GetController("IndexController"):ClaimReward()
	end,

	IndexClaimAll = function(button)
		knit.GetController("IndexController"):ClaimZone(button:GetAttribute("ZoneId"))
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
