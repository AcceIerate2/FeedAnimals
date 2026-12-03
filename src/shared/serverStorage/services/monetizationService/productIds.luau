-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local Configs = ReplicatedStorage.src.GameConfiguration
local eggsConfig = require(Configs.Gameplay.eggsConfig)
local offlineConfig = require(Configs.Economy.offlineConfig)
local plotUpgradeConfig = require(Configs.Gameplay.plotUpgradeConfig)
local shopConfig = require(Configs.Economy.shopConfig)
local statUpgradeConfig = require(Configs.Gameplay.statUpgradeConfig)
local treesConfig = require(Configs.Gameplay.treesConfig)
local zonesConfig = require(Configs.Gameplay.zonesConfig)
local weaponsConfig = require(Configs.Gameplay.weaponsConfig)
local notificationConfig = require(Configs.General.notificationConfig)

--[[
	EVERY developer product the game sells, and what each gives. The list is at the bottom: one line a product.
	(Game passes: passIds, beside this.)

	The id numbers are in GameConfiguration (the buttons need them on the client to prompt and show the live price),
	looked up here by name, so each is only ever written once.

	A new product:
		1. Create it on Roblox and put its id on its item in GameConfiguration.
		2. Add its line to the list (and for a new kind of product, a function like the ones under "What each gives").
	The server warns as it starts about any id in GameConfiguration with no line here.

	Grant(player) pays out, once per receipt (MonetizationService sees to that). Erroring leaves the receipt for
	Roblox to send again, so only error before anything's been given. A purchase that can't give what it was for pays
	cash instead (ShopService:PayInstead), as a refused receipt isn't refunded.
	Giftable: a gift request may send it to someone else. Everything else always goes to whoever paid.
]]
local ProductIds = {}

-- Helper Functions
local function add(name: string, id: number?, grant: (Player) -> (), giftable: boolean?)
	if not id or id == 0 then
		return -- no product made for it yet
	end
	if ProductIds[id] then
		warn(`[productIds] {name} has the same id ({id}) as {ProductIds[id].Name}: each needs its own`)
		return
	end
	ProductIds[id] = {
		Name = name,
		Giftable = giftable == true,
		Grant = function(player: Player)
			grant(player)
			return true
		end,
	}
end

local function missing(name: string)
	warn(`[productIds] There's no {name} in GameConfiguration`)
end

local function needsProfile(player: Player)
	if not knit.GetService("DataService"):GetProfile(player) then
		error("Profile not loaded") -- leaves the receipt unprocessed, to try again
	end
end

local function payInstead(player: Player, price: number, why: string)
	return knit.GetService("ShopService"):PayInstead(player, price, why)
end

-- What each gives ---------------------------------------------------------------------------------------------

-- Anything in the shop (shopConfig): pays out its Grant.
local function shopOffer(id: string, giftable: boolean?)
	local offer = shopConfig.Offers[id]
	if not offer then
		return missing(`shop offer {id}`)
	end
	local random = offer.Grant.Type == "ShopEgg"
	add(id, offer.ProductId, function(player: Player)
		local shop = knit.GetService("ShopService")
		if not shop:canGrant(offer.Grant) then
			error(`{id}'s rewards can't be granted yet`)
		end
		-- Waits (may yield), so before the profile check.
		local restricted = random and shop:isRestricted(player)
		needsProfile(player)
		local bought = if offer.OneTime then knit.GetService("DataService"):GetValueObject(player, "StarterPackBought") else nil
		local repeated = bought ~= nil and bought:Get() == true
		local rewards
		if repeated or restricted then
			rewards = payInstead(player, offer.DisplayPrice, if repeated then "Already Owned" else "Eggs Unavailable")
		else
			if bought then
				bought:Set(true) -- before granting, so two receipts at once can't both get it
			end
			local granted, result = pcall(shop.grant, shop, player, offer.Grant)
			if not granted then
				if bought then
					bought:Set(false)
				end
				error(result)
			end
			rewards = result
			shop.Client.Notify:Fire(player, notificationConfig.Make(shop:Describe(rewards), "Accept"))
		end
		shop.Client.Purchased:Fire(player, id, rewards)
	end, giftable and not random and not offer.OneTime) -- gifting would get round those two's checks
end

-- A weapon, theirs forever.
local function weapon(id: string)
	local item = weaponsConfig.Get(id)
	if not item then
		return missing(`weapon {id}`)
	end
	add(id, item.ProductId, function(player: Player)
		local weapons = knit.GetService("WeaponService")
		if weapons:Owns(player, id) then
			payInstead(player, item.DisplayPrice, "Already Owned")
			return
		end
		weapons:GiveWeapon(player, id)
		knit.GetService("MetricsService"):WeaponBought(player, id, "Robux")
		weapons.Client.WeaponGiven:Fire(player, item.Name)
	end)
end

-- The plot upgrade TO that level: only ever the very next one.
local function plotLevel(level: number)
	local data = plotUpgradeConfig.Levels[level]
	if not data then
		return missing(`plot level {level}`)
	end
	add(`Plot level {level}`, data.ProductId, function(player: Player)
		local plots = knit.GetService("PlotService")
		local plot = plots:GetPlayerPlot(player)
		if not plot then
			error("No plot yet") -- leaves the receipt unprocessed, to try again
		end
		local current = plots:GetPlotLevel(player)
		if current + 1 ~= level then
			-- Bought with cash while the prompt was up, or a level they can't have yet.
			payInstead(player, data.DisplayPrice, if current >= level then "Already Upgraded" else "Can't Upgrade")
			return
		end
		plots:setLevel(player, plot, level)
		knit.GetService("MetricsService"):Upgraded(player, "Plot", level, "Robux")
		plots.Client.Notify:Fire(player, plots:upgraded(level))
	end)
end

-- The tree upgrade TO that level: only ever the very next one.
local function treeLevel(level: number)
	local data = treesConfig.Levels[level]
	if not data then
		return missing(`tree level {level}`)
	end
	add(`Tree level {level}`, data.ProductId, function(player: Player)
		local trees = knit.GetService("TreeService")
		if not trees.Trees[player] then
			error("No tree yet") -- leaves the receipt unprocessed, to try again
		end
		local current = trees:GetLevel(player)
		if current + 1 ~= level then
			payInstead(player, data.DisplayPrice, if current >= level then "Already Upgraded" else "Can't Upgrade")
			return
		end
		-- The level's saved first, so an error rebuilding the tree mustn't fail the receipt.
		local ok, err = pcall(trees.setLevel, trees, player, level)
		if not ok then
			if trees:GetLevel(player) < level then
				error(err)
			end
			warn(`[productIds] Tree level {level} bought, but showing it failed: {err}`)
		end
		knit.GetService("MetricsService"):Upgraded(player, "Tree", level, "Robux")
		trees.Client.Notify:Fire(player, trees:upgraded(level).NotificationData)
	end)
end

-- One level of a stat. tier: which price (statUpgradeConfig Robux). A cheaper tier can't buy a dearer level (a
-- client can prompt any product).
local function statUpgrade(statName: string, tier: number)
	local stat = statUpgradeConfig.Stats[statName]
	local product = stat and stat.Robux and stat.Robux[tier]
	if not product then
		return missing(`{statName} upgrade tier {tier}`)
	end
	add(`{statName} upgrade {tier}`, product.ProductId, function(player: Player)
		needsProfile(player)
		local stats = knit.GetService("StatUpgradeService")
		local nextLevel = stats:GetLevel(player, statName) + 1
		local _, needed = statUpgradeConfig.RobuxFor(statName, nextLevel)
		if nextLevel > stats:GetLevelLimit(player, statName) or not needed or tier < needed then
			payInstead(player, product.DisplayPrice, "Can't Upgrade")
			return
		end
		-- The level is saved first, so an error showing it must not fail the receipt: its retry would give another.
		local ok, err = pcall(stats.setLevel, stats, player, statName, nextLevel)
		if not ok then
			if stats:GetLevel(player, statName) < nextLevel then
				error(err)
			end
			warn(`[productIds] {statName} {nextLevel} bought, but applying it failed: {err}`)
		end
		stats.Client.Notify:Fire(player, notificationConfig.Make(stats:upgradedText(player, statName, nextLevel), "Accept"))
	end)
end

-- Skips the egg they picked (by the egg's rarity), or if it's too late for that, a free skip.
local function eggSkip(rarity: string)
	local skip = eggsConfig.Skip[rarity]
	if not skip then
		return missing(`{rarity} egg skip`)
	end
	add(`{rarity} egg skip`, skip.ProductId, function(player: Player)
		needsProfile(player)
		knit.GetService("EggService"):boughtSkip(player, rarity)
	end, true)
end

-- Every growing egg finishes now, or with none growing, a free Grow All.
local function growAll()
	add("Grow All", eggsConfig.GrowAllProductId, function(player: Player)
		needsProfile(player)
		local eggs = knit.GetService("EggService")
		if eggs:anyGrowing(player) then
			eggs:GrowAll(player)
		else
			eggs:addSkipCredit(player, "All")
		end
	end, true)
end

-- Skips a boss respawn (zonesConfig.BossSkip tier): the zone they asked to skip, for the whole server. If it came
-- back on its own first, cash instead.
local function bossSkip(tierIndex: number)
	local tier = zonesConfig.BossSkip.Tiers[tierIndex]
	if not tier then
		return missing(`boss skip tier ${tierIndex}`)
	end
	add(`Skip Boss (${table.concat(tier.Zones, ", ")})`, tier.ProductId, function(player: Player)
		if not knit.GetService("BossService"):SkipRespawn(player, tierIndex) then
			payInstead(player, tier.DisplayPrice, "Boss Already Back")
		end
	end)
end

-- A permanent Fruit Boost level (treesConfig.FruitBoost.Levels). Already owning it or better pays cash instead.
local function fruitBoostLevel(level: number)
	local data = treesConfig.FruitBoost.Levels[level]
	if not data then
		return missing(`Fruit Boost level {level}`)
	end
	add(`Fruit Boost x{data.Multiplier}`, data.ProductId, function(player: Player)
		needsProfile(player)
		if not knit.GetService("TreeService"):SetFruitBoostLevel(player, level) then
			payInstead(player, data.DisplayPrice, "Already Owned")
		end
	end)
end

-- (old, no longer sold) timed x2 Fruits: a late receipt still adds its time.
local function oldFruitBoost()
	local boost = treesConfig.FruitBoost
	add("x2 Fruits (old)", boost.OldProductId, function(player: Player)
		knit.GetService("TreeService"):AddFruitBoost(player, boost.OldDuration)
	end)
end

-- Twice the cash they earned while away.
local function offlineDouble()
	add("Double offline cash", offlineConfig.DoubleProductId, function(player: Player)
		local data = knit.GetService("DataService")
		local pending = data:GetValueObject(player, "PendingOfflineCash")
		local claimed = data:GetValueObject(player, "LastOfflineClaim")
		local waiting, alreadyTaken = pending:Get() or 0, claimed:Get() or 0
		local given
		if waiting > 0 then
			given = waiting * 2
		elseif alreadyTaken > 0 then
			-- The panel shut while they paid, claiming it: they get the other half.
			given = alreadyTaken
		else
			payInstead(player, offlineConfig.DoubleDisplayPrice, "Nothing To Double")
			return
		end
		pending:Set(0)
		claimed:Set(0)
		knit.GetService("CashService"):ManipulatePlayerCash(player, given, "Addition", nil, nil, { Type = "IAP", Sku = "Double Offline Cash" })
		local message = `{notificationConfig.Highlight("Doubled")}! +{notificationConfig.Cash(given)}`
		knit.GetService("OfflineService").Client.Notify:Fire(player, notificationConfig.Make(message, "Accept"))
	end)
end

-- THE LIST ----------------------------------------------------------------------------------------------------

local GIFTABLE = true

-- Shop: Lava Eggs and the Starter Pack (ids: shopConfig)
shopOffer("SecretEgg1")
shopOffer("SecretEgg3")
shopOffer("SecretEgg10")
shopOffer("SecretEgg30")
shopOffer("StarterPack")

-- Shop: Cash packs (ids: shopConfig)
shopOffer("Cash1", GIFTABLE)
shopOffer("Cash2", GIFTABLE)
shopOffer("Cash3", GIFTABLE)
shopOffer("Cash4", GIFTABLE)
shopOffer("Cash5", GIFTABLE)

-- Shop: Fruit packs (ids: shopConfig)
shopOffer("Fruits1", GIFTABLE)
shopOffer("Fruits2", GIFTABLE)
shopOffer("Fruits3", GIFTABLE)
shopOffer("Fruits4", GIFTABLE)
shopOffer("Fruits5", GIFTABLE)

-- Shop: Health packs (ids: shopConfig)
shopOffer("Health1", GIFTABLE)
shopOffer("Health2", GIFTABLE)
shopOffer("Health3", GIFTABLE)
shopOffer("Health4", GIFTABLE)
shopOffer("Health5", GIFTABLE)

-- Boosts (ids: treesConfig, offlineConfig, shopConfig)
for level in treesConfig.FruitBoost.Levels do
	fruitBoostLevel(level)
end
oldFruitBoost()
for tierIndex in zonesConfig.BossSkip.Tiers do
	bossSkip(tierIndex)
end
offlineDouble()
shopOffer("CashBoost", GIFTABLE) -- x2 Cash: skipped until it has a product

-- Eggs (ids: eggsConfig)
growAll()
eggSkip("Common")
eggSkip("Uncommon")
eggSkip("Rare")
eggSkip("Epic")
eggSkip("Legendary")

-- Upgrade panel, three prices a stat (ids: statUpgradeConfig)
statUpgrade("Damage", 1)
statUpgrade("Damage", 2)
statUpgrade("Damage", 3)
statUpgrade("Speed", 1)
statUpgrade("Speed", 2)
statUpgrade("Speed", 3)
statUpgrade("Health", 1)
statUpgrade("Health", 2)
statUpgrade("Health", 3)
statUpgrade("MaxHealth", 1)
statUpgrade("MaxHealth", 2)
statUpgrade("MaxHealth", 3)

-- Weapons (ids: weaponsConfig)
weapon("WoodenClub")
weapon("FryingPan")
weapon("BoneClub")
weapon("Shovel")
weapon("Scythe")
weapon("Pitchfork")
weapon("Sledgehammer")
weapon("Machete")
weapon("Katana")
weapon("Spear")
weapon("Axe")
weapon("Sword")
weapon("MorningStar")
weapon("IceSword")
weapon("ThunderHammer")
weapon("Firebrand")
weapon("Trident")
weapon("GoldenTrident")

-- Plot levels (ids: plotUpgradeConfig)
plotLevel(2)
plotLevel(3)
plotLevel(4)
plotLevel(5)
plotLevel(6)
plotLevel(7)
plotLevel(8)

-- Tree levels (ids: treesConfig; 0 = no product yet, skipped)
treeLevel(2) -- Apple Tree
treeLevel(3) -- Pumpkin Patch
treeLevel(4) -- Dragon Fruit Cactus
treeLevel(5) -- Cherry Blossom Tree
treeLevel(6) -- Giant Sunflower
treeLevel(7) -- Banana
treeLevel(8) -- Snowy Pine
treeLevel(9) -- Mango
treeLevel(10) -- Lollipop Tree
treeLevel(11) -- Golden Apple
treeLevel(12) -- Glowshroom
treeLevel(13) -- Crystal

return ProductIds
