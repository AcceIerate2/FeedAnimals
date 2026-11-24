-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local friendBoostConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.friendBoostConfig)

-->
-- Friend Boost (friendBoostConfig): how many of each player's Roblox friends are in this server, kept up to date as
-- players join and leave, as their FriendBoost attribute (their cash multiplier: 1 = none). AnimalService multiplies
-- their animals' cash by it; FriendBoostController shows it.
local FriendBoostService = knit.CreateService({
	Name = "FriendBoostService",
	Client = {},
	Friends = {}, -- [player]: { [other player]: true } (who they're friends with here)
})

-- Public Methods
-- Their cash multiplier from friends here (1 = none).
function FriendBoostService:GetMultiplier(player: Player): number
	local value = player:GetAttribute("FriendBoost")
	return if typeof(value) == "number" then value else 1
end

-- Private Methods
function FriendBoostService:refresh(player: Player)
	local count = 0
	for _ in self.Friends[player] or {} do
		count += 1
	end
	player:SetAttribute("FriendBoost", friendBoostConfig.Multiplier(count))
end

-- Whether they're friends (asks Roblox; a failed check counts as not).
local function areFriends(a: Player, b: Player): boolean
	local ok, result = pcall(a.IsFriendsWith, a, b.UserId)
	return ok and result == true
end

function FriendBoostService:joined(player: Player)
	self.Friends[player] = self.Friends[player] or {}
	self:refresh(player)
	for _, other in Players:GetPlayers() do
		if other ~= player and areFriends(player, other) and player.Parent and other.Parent then
			self.Friends[player][other] = true
			self.Friends[other] = self.Friends[other] or {}
			self.Friends[other][player] = true
			self:refresh(other)
		end
	end
	self:refresh(player)
end

function FriendBoostService:left(player: Player)
	for other in self.Friends[player] or {} do
		local theirs = self.Friends[other]
		if theirs then
			theirs[player] = nil
			if other.Parent then
				self:refresh(other)
			end
		end
	end
	self.Friends[player] = nil
end

-- LifeCycle
function FriendBoostService:KnitStart()
	Players.PlayerAdded:Connect(function(player)
		self:joined(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:left(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(self.joined, self, player)
	end
end

return FriendBoostService
