local ReplicatedStorage = game:GetService("ReplicatedStorage")
local knit = require(ReplicatedStorage.src.Packages.knit)
local config = require(ReplicatedStorage.src.GameConfiguration.General.indexConfig)

local Service = knit.CreateService({ Name = "IndexService", Client = {} })

function Service.Client:ClaimReward(player, animalId)
	return self.Server:ClaimReward(player, animalId)
end

function Service:ClaimReward(player, animalId)
	if typeof(animalId) ~= "string" or not config.AnimalRewards[animalId] then
		return { Status = false, Reason = "Unknown animal." }
	end
	local profile = self.DataService:GetProfile(player)
	if not profile or not profile.ClaimedIndexRewards then
		return { Status = false, Reason = "Your collection is still loading." }
	end
	local claimed = profile.ClaimedIndexRewards:Get()
	if config.IsClaimed(claimed, animalId) then return { Status = false, Reason = "Already claimed." } end
	local discovered = profile.DiscoveredAnimals:Get()
	if discovered[animalId] ~= true then
		return { Status = false, Reason = "Discover this animal first!" }
	end
	-- These profile writes and currency helpers do not yield. Mark before notifying
	-- clients, so repeated requests cannot grant a second reward.
	local reward = config.AnimalRewards[animalId]
	local nextClaimed = table.clone(claimed)
	nextClaimed[animalId] = true
	profile.ClaimedIndexRewards:Set(nextClaimed)
	self.CashService:ManipulatePlayerCash(player, reward.Cash, "Addition", nil, nil, { Type = "Gameplay", Sku = "Index Reward" })
	self.TreeService:RewardFruits(player, reward.Fruits, { Type = "Gameplay", Sku = "Index Reward" })
	return { Status = true, Cash = reward.Cash, Fruits = reward.Fruits }
end

function Service.Client:ClaimZone(player, zoneId)
	return self.Server:ClaimZone(player, zoneId)
end

function Service.Client:ClaimAll(player)
	return self.Server:ClaimZone(player, nil)
end

-- CLAIM ALL: every reward they've discovered and not claimed yet (in one zone, or every zone when zoneId is nil),
-- paid out together.
function Service:ClaimZone(player, zoneId)
	if zoneId ~= nil and (typeof(zoneId) ~= "string" or not config.Rewards[zoneId]) then
		return { Status = false, Reason = "Unknown zone." }
	end
	local profile = self.DataService:GetProfile(player)
	if not profile or not profile.ClaimedIndexRewards then
		return { Status = false, Reason = "Your collection is still loading." }
	end
	local claimed = profile.ClaimedIndexRewards:Get()
	local discovered = profile.DiscoveredAnimals:Get()
	local nextClaimed = table.clone(claimed)
	local cash, fruits, count = 0, 0, 0
	for animalId, reward in config.AnimalRewards do
		if (zoneId == nil or reward.Zone == zoneId) and discovered[animalId] == true and not config.IsClaimed(claimed, animalId) then
			nextClaimed[animalId] = true
			cash += reward.Cash
			fruits += reward.Fruits
			count += 1
		end
	end
	if count == 0 then
		return { Status = false, Reason = "Nothing To Claim!" }
	end
	-- Marked before paying, so a second request finds nothing left.
	profile.ClaimedIndexRewards:Set(nextClaimed)
	self.CashService:ManipulatePlayerCash(player, cash, "Addition", nil, nil, { Type = "Gameplay", Sku = "Index Reward" })
	self.TreeService:RewardFruits(player, fruits, { Type = "Gameplay", Sku = "Index Reward" })
	return { Status = true, Cash = cash, Fruits = fruits, Count = count }
end

function Service:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.TreeService = knit.GetService("TreeService")
end

return Service
