-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local afkConfig = require(ReplicatedStorage.src.GameConfiguration.General.afkConfig)

-- Essentials
local player = Players.LocalPlayer

-->
-- Auto rejoin (afkConfig): once they've been idle long enough that Roblox is about to kick them, asks AfkService to
-- teleport them back in.
local AfkController = knit.CreateController({
	Name = "AfkController",
	LastAsked = -math.huge,
})

-- LifeCycle
function AfkController:KnitStart()
	if not afkConfig.Enabled then
		return
	end
	local afkService = knit.GetService("AfkService")
	player.Idled:Connect(function(idleTime: number)
		if idleTime < afkConfig.RejoinAfter or os.clock() - self.LastAsked < afkConfig.RetryAfter then
			return
		end
		self.LastAsked = os.clock()
		afkService:Rejoin():catch(warn)
	end)
end

return AfkController
