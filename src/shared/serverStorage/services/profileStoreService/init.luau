-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

-- Packages
local profileStore = require(ServerStorage.src.Packages.profileStore)
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Helper Functions
-- A copy of a table and every table inside it (nothing shared with the original).
local function deepCopy(original: { [any]: any }): { [any]: any }
	local copy = {}
	for key, value in original do
		copy[key] = if typeof(value) == "table" then deepCopy(value) else value
	end
	return copy
end

-->
local ProfileStoreService = knit.CreateService({
	Name = "ProfileStoreService",
	Client = {},
	Profiles = {},
	Config = require(script.config),
})

function ProfileStoreService:getProfile(player: Player)
	return self.Profiles[player]
end

-- create a new profile session
function ProfileStoreService:newSession(player: Player)
	local profile = self.ProfileStore:StartSessionAsync(`{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if not profile then
		player:Kick(`Profile load fail - Please rejoin`)
		return nil -- (PlayerService sees no profile and stops loading them)
	end

	profile:AddUserId(player.UserId) -- GDPR Compliance
	profile:Reconcile() -- Fills in missing variables from PROFILE_TEMPLATE

	-- profile session-end cleanup
	profile.OnSessionEnd:Connect(function()
		self.Profiles[player] = nil
		player:Kick(`Profile session ended - Please rejoin`)
	end)

	if player.Parent ~= Players then
		profile:EndSession()
	end

	-- Fresh data in Studio and for the test account: a deep COPY of the template. (Handing them the template
	-- itself made it their live data, so whatever they earned became every new player's starting data.)
	if RunService:IsStudio() or player.UserId == 12029229177 then
		profile.Data = deepCopy(self.Config.DataTemplate)
	end

	self.Profiles[player] = profile
	print(`Profile loaded for {player.Name}.`)

	local profileDisconnectFunctionData = {
		["Function"] = self.endSession,
		["Args"] = { self, player },
	}

	return profile, profileDisconnectFunctionData
end

function ProfileStoreService:endSession(player: Player)
	local profile = self.Profiles[player]
	if not profile then
		return
	end

	profile.Data.LastSeen = os.time()
	profile.Data.JoinedBefore = true

	profile:EndSession()
	print(`Ended Profile Session for {player.Name}.`)
end

function ProfileStoreService:KnitInit()
	local profileTemplate = self.Config.DataTemplate

	-- Fixed names so data carries over between servers; Studio playtests keep their own, apart from live players.
	local profileStoreName = if RunService:IsStudio() then self.Config.StudioStoreName else self.Config.StoreName
	self.ProfileStore = profileStore.New(profileStoreName, profileTemplate)
end

return ProfileStoreService
