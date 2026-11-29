-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local offlineConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.offlineConfig)

-->
-- Offline earnings (offlineConfig): once a session, when their plot loads, the cash their animals earned while they
-- were away (since their last session ended) is put aside as PendingOfflineCash, with how long they were gone
-- (LastOfflineSeconds), for the Welcome Back panel to show (OfflineEarningsController). Okay! claims it; the
-- Double it! product gives twice as much (monetizationService.productIds).
local OfflineService = knit.CreateService({
	Name = "OfflineService",
	Client = {
		Notify = knit.CreateSignal(), -- (notificationData): what Double It gave
	},
	Config = offlineConfig,
	Prepared = {}, -- [player]: true once their time away has been worked out this session
})

-- Client Exposed Methods
function OfflineService.Client:Claim(player: Player)
	return self.Server:Claim(player)
end

-- Public Methods
-- Okay! on the Welcome Back panel: what they earned while away, into their cash.
function OfflineService:Claim(player: Player)
	if not self.Prepared[player] then
		return { Status = false, Reason = "Your offline cash is still loading." }
	end
	local pending = self.DataService:GetValueObject(player, "PendingOfflineCash")
	local amount = pending:Get() or 0
	if amount <= 0 then
		return { Status = false, Reason = "No offline cash to claim." }
	end
	pending:Set(0)
	self.DataService:GetValueObject(player, "LastOfflineClaim"):Set(amount)
	self.CashService:ManipulatePlayerCash(player, amount, "Addition", nil, nil, { Type = "TimedReward", Sku = "Offline Earnings" })
	return { Status = true, Amount = amount }
end

-- Private Methods
function OfflineService:prepare(player: Player)
	if self.Prepared[player] then
		return
	end
	self.Prepared[player] = true
	local lastSeen = self.DataService:GetValue(player, "LastSeen") or 0
	local joinedBefore = self.DataService:GetValue(player, "JoinedBefore")
	-- From now on "still here" is saved every SeenInterval (only after reading when they were last here).
	self:keepSeen(player)
	if not joinedBefore or lastSeen <= 0 then
		return
	end
	local seconds = math.max(os.time() - lastSeen, 0)
	local reward = self.Config.OfflineCash(self.AnimalService:GetCashPerSecond(player, true), seconds)
	if reward > 0 then
		self.DataService:GetValueObject(player, "LastOfflineSeconds"):Set(seconds)
		local pending = self.DataService:GetValueObject(player, "PendingOfflineCash")
		pending:Set((pending:Get() or 0) + reward)
	end
end

-- Saves the time every so often while they're here (leaving saves it too: ProfileStoreService), so if the server
-- crashes, their next visit only counts from about when it went down, not their whole session as "away".
function OfflineService:keepSeen(player: Player)
	task.spawn(function()
		while self.Prepared[player] and player.Parent == Players do
			local seen = self.DataService:GetValueObject(player, "LastSeen")
			if seen then
				seen:Set(os.time())
			end
			task.wait(self.Config.SeenInterval)
		end
	end)
end

-- LifeCycle
function OfflineService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.AnimalService = knit.GetService("AnimalService")
	self.PlotService = knit.GetService("PlotService")

	self.PlotService.PlotLoaded:Connect(function(player: Player)
		self:prepare(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self.Prepared[player] = nil
	end)
end

return OfflineService
