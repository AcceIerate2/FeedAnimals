-- Roblox Services
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.Economy.freeGiftConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)

-->
-- The Free Fruits gift (freeGiftConfig): once a player, if they're in the group. The server decides both.
local FreeGiftService = knit.CreateService({
	Name = "FreeGiftService",
	Client = {},
	Checking = {}, -- [player]: true while their membership is being looked up
	LastCheck = {}, -- [player]: os.clock() of their last look-up
})

function FreeGiftService.Client:Claim(player: Player)
	return self.Server:Claim(player)
end

-- Public Methods
-- { Status, NotificationData, NeedsJoin = true when being in the group is all that's missing, TooSoon = true when
-- they asked again within the Cooldown }
function FreeGiftService:Claim(player: Player)
	local profile = self.DataService:GetProfile(player)
	if not profile or not profile.FreeGiftClaimed then
		return notificationConfig.Failed(`Still {notificationConfig.Highlight("Loading")}!`)
	end
	if profile.FreeGiftClaimed:Get() then
		return notificationConfig.Failed(`Already {notificationConfig.Bad("Claimed")}!`)
	end
	local now = os.clock()
	if self.Checking[player] or now - (self.LastCheck[player] or -math.huge) < config.Cooldown then
		local response = notificationConfig.Failed(`Try Again {notificationConfig.Highlight("Soon")}!`)
		response.TooSoon = true
		return response
	end

	knit.GetService("MetricsService"):GiftClaimPressed(player)
	self.Checking[player], self.LastCheck[player] = true, now
	local member = self:isMember(player)
	self.Checking[player] = nil

	-- The look-up yields: they may have left, or been given it meanwhile.
	profile = self.DataService:GetProfile(player)
	if not profile or profile.FreeGiftClaimed:Get() then
		return notificationConfig.Failed(`Couldn't {notificationConfig.Bad("Claim")}!`)
	end
	if not member then
		local response = notificationConfig.Failed(`{notificationConfig.Highlight("Join The Group")} To Claim!`)
		response.NeedsJoin = true
		return response
	end

	profile.FreeGiftClaimed:Set(true) -- before paying, so it can't pay twice
	self.TreeService:RewardFruits(player, config.Fruits, { Type = "Gameplay", Sku = "Free Fruits Gift" })
	knit.GetService("MetricsService"):GiftClaimed(player)
	return notificationConfig.Succeeded(`Got {notificationConfig.Good(`{config.Fruits} Fruits`)}!`)
end

-- Private Methods
-- IsInGroupAsync can keep saying no all session to someone who joined from the prompt, so the other two are asked too.
function FreeGiftService:isMember(player: Player): boolean
	local ok, inGroup = pcall(player.IsInGroupAsync, player, config.GroupId)
	if ok and inGroup then
		return true
	end
	local gotRoles, roles = pcall(GroupService.GetRolesInGroupAsync, GroupService, player.UserId, config.GroupId)
	if gotRoles and roles.IsMember then
		return true
	end
	local gotGroups, groups = pcall(GroupService.GetGroupsAsync, GroupService, player.UserId)
	if gotGroups then
		for _, group in groups do
			if group.Id == config.GroupId then
				return true
			end
		end
	end
	return false
end

-- LifeCycle
function FreeGiftService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.TreeService = knit.GetService("TreeService")
end

function FreeGiftService:KnitStart()
	Players.PlayerRemoving:Connect(function(player: Player)
		self.Checking[player], self.LastCheck[player] = nil, nil
	end)
end

return FreeGiftService
