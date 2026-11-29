-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local sellConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.sellConfig)

-- Helper Functions
local function notify(message: string, success: boolean)
	return if success then notificationConfig.Succeeded(message) else notificationConfig.Failed(message)
end


-->
-- The Sell stand: sells the animals and eggs in a player's hotbar (animals that aren't out on their plot, eggs that
-- aren't planted) for cash. SellController picks them in the Sell panel.
local SellService = knit.CreateService({
	Name = "SellService",
	Client = {},
	Config = sellConfig,
})

-- Client Exposed Methods
-- selection: { Animals = { uid, ... }, Eggs = { [eggId] = count } }
function SellService.Client:Sell(player: Player, selection)
	return self.Server:Sell(player, selection)
end

-- Public Methods
function SellService:Sell(player: Player, selection)
	if typeof(selection) ~= "table" or not self.DataService:GetProfile(player) then
		return { Status = false }
	end
	if not self:nearStand(player) then
		return notify(`Go To The {notificationConfig.Highlight("Sell Stand")}!`, false)
	end

	local animals = self.DataService:GetValue(player, "Animals")
	local sellAnimals, sellEggs, total, count = {}, {}, 0, 0

	-- Only what's in their hotbar: animals not out on their plot, eggs they have.
	for _, uid in if typeof(selection.Animals) == "table" then selection.Animals else {} do
		local animal = typeof(uid) == "string" and animals[uid]
		if animal and not animal.Active and not sellAnimals[uid] then
			sellAnimals[uid] = true
			total += self.Config.AnimalValue(animal.Animal, animal.Weight, animal.Mutation, animal.BaseWeight)
			count += 1
		end
	end
	-- Eggs by their weights ({ [eggId] = { weight, ... } }): only ones they hold, each worth its own weight.
	for eggId, weights in if typeof(selection.Eggs) == "table" then selection.Eggs else {} do
		if typeof(eggId) ~= "string" or typeof(weights) ~= "table" then
			continue
		end
		local kind = self.EggService.Config.Eggs[eggId]
		if not kind or kind.Mystery then
			continue -- mystery eggs aren't for selling
		end
		local held = self.EggService:heldWeights(player, eggId)
		local picked = {}
		for _, weight in weights do
			local index = typeof(weight) == "number" and table.find(held, weight)
			if index then
				table.remove(held, index)
				table.insert(picked, weight)
				total += self.Config.EggValue(eggId, weight)
				count += 1
			end
		end
		if #picked > 0 then
			sellEggs[eggId] = picked
		end
	end
	if count == 0 then
		return notify(`Pick Something To {notificationConfig.Highlight("Sell")}!`, false)
	end

	self.DataService:GetValueObject(player, "Animals"):Update(function(saved)
		for uid in sellAnimals do
			saved[uid] = nil
		end
	end)
	for eggId, weights in sellEggs do
		self.EggService:TakeEggs(player, eggId, weights)
	end
	self.CashService:ManipulatePlayerCash(player, total, "Addition", nil, nil, { Type = "Shop", Sku = "Sell" })
	-- A cash register ka-ching on top of the Accept (SoundService.src.Sfx.Cash.Register).
	return notificationConfig.Succeeded(`Sold For {notificationConfig.Cash(total)}!`, "Accept", {
		Layer = SoundService.src.Sfx.Cash:FindFirstChild("Register") :: Sound?,
	})
end

-- Private Methods
function SellService:nearStand(player: Player): boolean
	local stand = workspace:FindFirstChild("Stands") and workspace.Stands:FindFirstChild("SellStand")
	local hitbox = stand and stand:FindFirstChild("Hitbox")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not hitbox or not root then
		return false
	end
	return (root.Position - hitbox.Position).Magnitude <= self.Config.StandDistance
end

-- LifeCycle
function SellService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.EggService = knit.GetService("EggService")
end

return SellService
