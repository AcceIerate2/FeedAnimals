-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local afkConfig = require(ReplicatedStorage.src.GameConfiguration.General.afkConfig)

-->
-- Auto rejoin (afkConfig): teleports an idle player back into the game just before Roblox's 20 minute AFK kick
-- (AfkController asks). Back into this same server if it has room, otherwise any server. Their data saves on the way
-- out like any leave.
local AfkService = knit.CreateService({
	Name = "AfkService",
	Client = {},
	LastTry = {}, -- [player]: os.clock() of their last teleport
})

-- Client Exposed Methods
function AfkService.Client:Rejoin(player: Player)
	return self.Server:Rejoin(player)
end

-- Public Methods
-- Returns whether the teleport went off (it can still fail on Roblox's side; they can ask again).
function AfkService:Rejoin(player: Player): boolean
	if not afkConfig.Enabled or os.clock() - (self.LastTry[player] or -math.huge) < afkConfig.RetryAfter then
		return false
	end
	self.LastTry[player] = os.clock()
	if RunService:IsStudio() then
		warn(`[AfkService] {player.Name} would rejoin now (teleports don't work in Studio)`)
		return false
	end
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = game.JobId
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player }, options)
	if not ok then
		-- This server is full (or gone): any server will do.
		ok, err = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player })
	end
	if not ok then
		warn(`[AfkService] Couldn't rejoin {player.Name}: {err}`)
	end
	return ok
end

-- LifeCycle
function AfkService:KnitStart()
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		self.LastTry[player] = nil
	end)
end

return AfkService
