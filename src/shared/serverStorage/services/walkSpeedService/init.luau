-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local walkSpeedConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.walkSpeedConfig)
local statUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.statUpgradeConfig)

-->
-- Sets each player's Humanoid.WalkSpeed from their Speed upgrade, and caps it while Slow Mode
-- (the HUD switch) is on.
local WalkSpeedService = knit.CreateService({
	Name = "WalkSpeedService",
	Client = {},
	Config = walkSpeedConfig,
	SlowMode = {}, -- [player] = true while their Slow Mode is on
})

-- Client Exposed Methods
function WalkSpeedService.Client:SetSlowMode(player: Player, isEnabled: boolean)
	if not TypeCheck.boolean(isEnabled) then
		return
	end
	self.Server.SlowMode[player] = isEnabled or nil
	self.Server:Refresh(player)
end

-- Public Methods
function WalkSpeedService:GetWalkSpeed(player: Player): number
	local walkSpeed = statUpgradeConfig.GetWalkSpeed(self.StatUpgradeService:GetLevel(player, "Speed"))
	if self.SlowMode[player] then
		return math.min(walkSpeed, self.Config.SlowModeSpeed)
	end
	return walkSpeed
end

-- Call after anything that changes a player's walk speed (Speed upgrades, Slow Mode).
function WalkSpeedService:Refresh(player: Player)
	if not self.DataService:GetProfile(player) then
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = self:GetWalkSpeed(player)
	end
end

-- LifeCycle
function WalkSpeedService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.PlayerService = knit.GetService("PlayerService")
	self.StatUpgradeService = knit.GetService("StatUpgradeService")
end

function WalkSpeedService:KnitStart()
	self.PlayerService.CharacterAdded:Connect(function(player: Player, character: Model)
		character:WaitForChild("Humanoid", 10)
		self:Refresh(player)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		self.SlowMode[player] = nil
	end)
end

return WalkSpeedService
