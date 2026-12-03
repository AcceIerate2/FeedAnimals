-- Roblox Services
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local mysteryEggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.mysteryEggsConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-->
local ShopService = knit.CreateService({
	Name = "ShopService",
	Client = {
		-- (offerId, rewards) to the buyer, after paying out: their screen celebrates it (ShopController). rewards is
		-- a list of { Type, Amount?, Animal?, Mutation?, Weapon? } of what they actually got.
		Purchased = knit.CreateSignal(),
		Notify = knit.CreateSignal(), -- (notificationData) to the buyer
	},
	Config = shopConfig,
})

-- Public Methods
-- Whether the Starter Pack is still on offer to them, and when its window closes (unix time).
function ShopService.Client:GetStarterPack(player: Player)
	return self.Server:GetStarterPack(player)
end

function ShopService:GetStarterPack(player: Player)
	local pack = self.Config.Offers.StarterPack
	if not pack or not self.DataService:GetProfile(player) then
		return { Available = false }
	end
	local firstPlayed = self:firstPlayed(player)
	local endsAt = firstPlayed + (pack.WindowHours or 72) * 3600
	local bought = self.DataService:GetValue(player, "StarterPackBought") == true
	return { Available = not bought and os.time() < endsAt, EndsAt = endsAt }
end

-- Private Methods
-- When they first played (set the first time it's asked).
function ShopService:firstPlayed(player: Player): number
	local value = self.DataService:GetValueObject(player, "FirstPlayed")
	local first = value and value:Get()
	if typeof(first) ~= "number" or first <= 0 then
		first = os.time()
		if value then
			value:Set(first)
		end
	end
	return first
end

-- Their current figures, for packs that scale with them (shopConfig.ScaledAmount).
function ShopService:scaled(player: Player, grant): number
	local animalService = knit.GetService("AnimalService")
	local treeService = knit.GetService("TreeService")
	local statService = knit.GetService("StatUpgradeService")
	return self.Config.ScaledAmount(
		grant,
		animalService:GetCashPerSecond(player),
		treeService:GetFruitsPerSecond(player),
		statService:GetBaseHealth(player) -- not their max health, which has earlier packs in it
	)
end

-- Every kind of reward the shop sells. Each pays out and returns what it gave (for the celebration).
function ShopService:getGranters()
	return {
		Cash = function(player: Player, grant)
			local amount = self:scaled(player, grant)
			self.CashService:ManipulatePlayerCash(player, amount, "Addition", nil, nil, { Type = "IAP", Sku = "Cash Pack" })
			return { Type = "Cash", Amount = amount }
		end,
		Fruits = function(player: Player, grant)
			local amount = self:scaled(player, grant)
			knit.GetService("TreeService"):RewardFruits(player, amount, { Type = "IAP", Sku = "Fruits Pack" }) -- with the big reward effect
			return { Type = "Fruits", Amount = amount }
		end,
		Health = function(player: Player, grant)
			local amount = self:scaled(player, grant)
			knit.GetService("StatUpgradeService"):AddBonusHealth(player, amount)
			return { Type = "Health", Amount = amount }
		end,
		Weapon = function(player: Player, grant)
			knit.GetService("WeaponService"):GiveWeapon(player, grant.Weapon)
			return { Type = "Weapon", Weapon = grant.Weapon }
		end,
		Animal = function(player: Player, grant)
			local mutation = grant.Mutation or "Normal"
			knit.GetService("AnimalService"):GiveAnimal(player, grant.Animal, nil, nil, mutation)
			return { Type = "Animal", Animal = grant.Animal, Mutation = mutation }
		end,
		FruitBoost = function(player: Player, grant)
			knit.GetService("TreeService"):AddFruitBoost(player, grant.Seconds)
			return { Type = "FruitBoost", Amount = grant.Seconds }
		end,
		-- A permanent Fruit Boost level (nothing if they own it or better already).
		FruitBoostLevel = function(player: Player, grant)
			if knit.GetService("TreeService"):SetFruitBoostLevel(player, grant.Level) then
				return { Type = "FruitBoostLevel", Level = grant.Level }
			end
			return nil
		end,
		CashBoost = function(player: Player, grant)
			local value = self.DataService:GetValueObject(player, "CashBoostUntil")
			local current = value:Get()
			local untilTime = math.max(if typeof(current) == "number" then current else 0, os.time()) + grant.Seconds
			value:Set(untilTime)
			player:SetAttribute("CashBoostUntil", untilTime)
			return { Type = "CashBoost", Amount = grant.Seconds }
		end,
		-- Unopened: what's inside is rolled when it hatches (EggService, mysteryEggsConfig).
		ShopEgg = function(player: Player, grant)
			local pack = mysteryEggsConfig.Packs[grant.Pack]
			local amount = grant.Amount or 1
			knit.GetService("EggService"):GiveEgg(player, pack.EggId, amount)
			return { Type = "MysteryEgg", Pack = grant.Pack, Amount = amount }
		end,
	}
end

function ShopService:canGrant(grant): boolean
	local granters = self.Granters
	if grant.Type == "Bundle" then
		for _, item in grant.Items do
			if not granters[item.Type] then
				return false
			end
		end
		return true
	end
	if grant.Type == "ShopEgg" and not mysteryEggsConfig.Packs[grant.Pack or ""] then
		return false -- no such pack
	end
	return granters[grant.Type] ~= nil
end

-- Pays out a grant; returns the list of rewards given.
function ShopService:grant(player: Player, grant)
	local rewards = {}
	local function add(given)
		if typeof(given) == "table" and given.Type == nil then
			for _, each in given do
				table.insert(rewards, each)
			end
		elseif given then
			table.insert(rewards, given)
		end
	end
	if grant.Type == "Bundle" then
		for _, item in grant.Items do
			add(self.Granters[item.Type](player, item))
		end
	else
		add(self.Granters[grant.Type](player, grant))
	end
	return rewards
end

-- A short "+$4.2M Cash!" style line for the notification.
local function describe(rewards): string
	local first = rewards[1]
	if not first then
		return "Purchase Complete!"
	end
	if #rewards > 1 then
		return `{notificationConfig.Good("Pack")} Unlocked!`
	elseif first.Type == "Cash" then
		return `+{notificationConfig.Cash(first.Amount)} Cash!`
	elseif first.Type == "Fruits" then
		return `{notificationConfig.Good(`+{NumberShortner(first.Amount)}`)} Fruits!`
	elseif first.Type == "Health" then
		return `{notificationConfig.Good(`+{NumberShortner(first.Amount)}`)} Max Health!`
	elseif first.Type == "MysteryEgg" then
		local count = first.Amount or 1
		local name = `{mysteryEggsConfig.Packs[first.Pack].Name} Egg{if count == 1 then "" else "s"}`
		return `+{notificationConfig.Good(tostring(count))} {notificationConfig.Highlight(name)}!`
	elseif first.Type == "CashBoost" then
		return `{notificationConfig.Good("x2 Cash")} Activated!`
	end
	return "Purchase Complete!"
end

-- A purchase that can't give what it was for pays cash instead, saying why: refusing the receipt wouldn't refund it.
-- Returns what it paid.
function ShopService:PayInstead(player: Player, price: number, why: string)
	local rewards = self:grant(player, self.Config.CashEquivalent(price))
	local message = `{notificationConfig.Highlight(why)}! +{notificationConfig.Cash(rewards[1].Amount)} Instead`
	self.Client.Notify:Fire(player, notificationConfig.Make(message, "Accept"))
	return rewards
end

-- What a purchase's notification says it gave.
function ShopService:Describe(rewards): string
	return describe(rewards)
end

-- Asks Roblox whether they may buy paid random items, until it answers: their PaidRandomItemsRestricted attribute
-- (until it's set, the Lava Eggs stay hidden).
function ShopService:checkPolicy(player: Player)
	while player.Parent == Players do
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if ok and typeof(info) == "table" then
			player:SetAttribute("PaidRandomItemsRestricted", info.ArePaidRandomItemsRestricted ~= false)
			return
		end
		warn(`[ShopService] Policy check failed for {player.Name}: {info}`)
		task.wait(self.Config.RandomItems.Retry)
	end
end

-- Whether they're barred from paid random items, waiting for the check if it's still out.
function ShopService:isRestricted(player: Player): boolean
	local deadline = os.clock() + self.Config.RandomItems.Wait
	while player:GetAttribute("PaidRandomItemsRestricted") == nil do
		if player.Parent ~= Players or os.clock() > deadline then
			error("Policy not known yet") -- leaves the receipt unprocessed, to try again
		end
		task.wait(0.2)
	end
	return player:GetAttribute("PaidRandomItemsRestricted") ~= false
end

-- Their saved x2 Cash time shows on every screen (CashBoostUntil attribute), like x2 Fruits.
function ShopService:showCashBoost(player: Player)
	local untilTime = self.DataService:GetValue(player, "CashBoostUntil")
	player:SetAttribute("CashBoostUntil", if typeof(untilTime) == "number" and untilTime > os.time() then untilTime else nil)
end

-- LifeCycle
function ShopService:KnitInit()
	self.CashService = knit.GetService("CashService")
	self.DataService = knit.GetService("DataService")
	self.Granters = self:getGranters()
end

function ShopService:KnitStart()
	Players.PlayerAdded:Connect(function(player: Player)
		self:checkPolicy(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(self.checkPolicy, self, player)
	end
	knit.GetService("PlotService").PlotLoaded:Connect(function(player: Player)
		self:firstPlayed(player)
		self:showCashBoost(player)
	end)
end

return ShopService
