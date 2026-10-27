-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local statUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.statUpgradeConfig)

-- Helper Functions
local function failed(message: string)
	return {
		Status = false,
		NotificationData = {
			Message = message,
			Color = Color3.fromRGB(255, 0, 0),
			Sound = SoundService.src.Sfx.NotificationSounds.Decline,
		},
	}
end

-->
local StatUpgradeService = knit.CreateService({
	Name = "StatUpgradeService",
	Client = {},
	Config = statUpgradeConfig,
})

-- Client Exposed Methods
function StatUpgradeService.Client:Upgrade(player: Player, statName: string)
	return self.Server:Upgrade(player, statName)
end

-- Public Methods
function StatUpgradeService:GetLevel(player: Player, statName: string): number
	local stat = self.Config.Stats[statName]
	local level = self.DataService:GetValue(player, stat.DataKey)
	return math.clamp(if typeof(level) == "number" then level else 1, 1, stat.MaxLevel)
end

-- Damage systems multiply by this; also on the player as the DamageMultiplier / SpeedMultiplier attributes.
function StatUpgradeService:GetMultiplier(player: Player, statName: string): number
	return self.Config.GetMultiplier(statName, self:GetLevel(player, statName))
end

function StatUpgradeService:Upgrade(player: Player, statName: string)
	local stat = typeof(statName) == "string" and self.Config.Stats[statName]
	if not stat then
		return { Status = false }
	end

	local level = self:GetLevel(player, statName)
	if level >= stat.MaxLevel then
		return failed(`Your {statName} is already maxed!`)
	end

	local cost = self.Config.GetCost(statName, level)
	if not self.CashService:CanAfford(player, cost) then
		return failed(`You need ${NumberShortner(cost)} to upgrade your {statName}!`)
	end

	self.CashService:ManipulatePlayerCash(player, -cost, "Addition")
	self.DataService:GetValueObject(player, stat.DataKey):Set(level + 1)
	self:applyMultipliers(player)

	return {
		Status = true,
		NotificationData = {
			Message = `{statName} upgraded to <font color="rgb(120, 235, 80)">{self.Config.FormatMultiplier(self.Config.GetMultiplier(statName, level + 1))}</font>!`,
			Color = Color3.fromRGB(255, 255, 255),
			Sound = SoundService.src.Sfx.NotificationSounds.Generic,
		},
	}
end

-- Private Methods
function StatUpgradeService:applyMultipliers(player: Player)
	for statName in self.Config.Stats do
		player:SetAttribute(`{statName}Multiplier`, self:GetMultiplier(player, statName))
	end
	self.WalkSpeedService:Refresh(player)
end

-- LifeCycle
function StatUpgradeService:KnitInit()
	self.PlayerService = knit.GetService("PlayerService")
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.WalkSpeedService = knit.GetService("WalkSpeedService")

	self.PlayerService.CharacterAdded:Connect(function(player: Player)
		self:applyMultipliers(player)
	end)
end

return StatUpgradeService
