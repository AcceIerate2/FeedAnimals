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

	DropEgg = function()
		knit.GetController("CarryController"):DropEgg()
	end,

	InviteFriends = function()
		knit.GetController("FriendBoostController"):Invite()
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

	BuyFruitBoost = function()
		knit.GetController("TreeController"):BuyFruitBoost()
	end,

	StopWatering = function()
		knit.GetController("WateringController"):Stop()
	end,

	ClaimWateringBoost = function(button)
		knit.GetController("WateringController"):ClaimBoost(button)
	end,

	ClaimFreeGift = function()
		knit.GetController("FreeGiftController"):Claim()
	end,

	JoinGroup = function()
		knit.GetController("FreeGiftController"):Join()
	end,

	FavoriteGame = function()
		knit.GetController("FreeGiftController"):Favorite()
	end,

	CloseInventory = function()
		knit.GetController("InventoryController"):Close()
	end,

	ClaimOfflineFruits = function()
		knit.GetController("OfflineEarningsController"):Claim()
	end,

	DoubleOfflineFruits = function()
		knit.GetController("OfflineEarningsController"):Double()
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

	SkipEgg = function(button)
		knit.GetController("EggController"):SkipEgg(button:GetAttribute("EggUid"))
	end,

	ShowEggOdds = function()
		knit.GetController("EggOddsController"):Show(true)
	end,

	HideEggOdds = function()
		knit.GetController("EggOddsController"):Show(false)
	end,

	RobuxUpgradeStat = function(button)
		knit.GetController("StatUpgradeController"):RequestRobuxUpgrade(button:GetAttribute("Stat"))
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

	FeedFromList = function(button)
		knit.GetController("AnimalSelectController"):FeedFromList(button:GetAttribute("AnimalUid"))
	end,

	IndexSelect = function(button)
		knit.GetController("IndexController"):Select(button:GetAttribute("AnimalId"))
	end,

	IndexClaim = function()
		knit.GetController("IndexController"):ClaimReward()
	end,

	-- The Skip button under a boss's respawn countdown (BossController): its zone is on the button.
	SkipBossRespawn = function(button)
		local zoneName = TypeCheck.Instance(button) and button:GetAttribute("Zone")
		if typeof(zoneName) == "string" then
			knit.GetController("BossController"):skipRespawn(zoneName)
		end
	end,

	IndexClaimAll = function()
		knit.GetController("IndexController"):ClaimAll()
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
