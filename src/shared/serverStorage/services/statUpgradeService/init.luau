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

	local name = stat.DisplayName or statName
	local level = self:GetLevel(player, statName)
	if level >= stat.MaxLevel then
		return failed(`Your {name} is already maxed!`)
	end
	-- Health only goes as high as their Max Health allows.
	if level >= self:GetLevelLimit(player, statName) then
		local capName = self.Config.Stats[stat.CappedBy].DisplayName or stat.CappedBy
		return failed(`Upgrade your {capName} to buy more {name}!`)
	end

	local cost = self.Config.GetCost(statName, level)
	if not self.CashService:CanAfford(player, cost) then
		return failed(`You need ${NumberShortner(cost)} to upgrade your {name}!`)
	end

	self.CashService:ManipulatePlayerCash(player, -cost, "Addition")
	self.DataService:GetValueObject(player, stat.DataKey):Set(level + 1)
	self:applyMultipliers(player)
	if stat.Kind == "Health" then
		self:applyHealth(player, true)
	end

	return {
		Status = true,
		NotificationData = {
			Message = `{name} upgraded to <font color="rgb(120, 235, 80)">{self.Config.FormatValue(statName, level + 1)}</font>!`,
			Color = Color3.fromRGB(255, 255, 255),
			Sound = SoundService.src.Sfx.NotificationSounds.Generic,
		},
	}
end

-- The highest level of this stat they can buy right now (Health: what their Max Health allows).
function StatUpgradeService:GetLevelLimit(player: Player, statName: string): number
	return self.Config.GetLevelLimit(statName, function(other: string)
		return self:GetLevel(player, other)
	end)
end

-- Private Methods
function StatUpgradeService:applyMultipliers(player: Player)
	for statName, stat in self.Config.Stats do
		if stat.Kind == "Multiplier" then
			player:SetAttribute(`{statName}Multiplier`, self:GetMultiplier(player, statName))
		end
	end
	self.WalkSpeedService:Refresh(player)
end

-- Their character's max health from their Health level; refill tops them up to it (after buying more).
function StatUpgradeService:applyHealth(player: Player, refill: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local maxHealth = self.Config.GetHealth(self:GetLevel(player, "Health"))
	local gained = maxHealth - humanoid.MaxHealth
	humanoid.MaxHealth = maxHealth
	humanoid.Health = if refill then maxHealth else math.min(humanoid.Health + math.max(gained, 0), maxHealth)
end

-- LifeCycle
function StatUpgradeService:KnitInit()
	self.PlayerService = knit.GetService("PlayerService")
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.WalkSpeedService = knit.GetService("WalkSpeedService")

	self.PlayerService.CharacterAdded:Connect(function(player: Player, character: Model)
		self:applyMultipliers(player)
		-- A fresh character starts full at their max health.
		task.spawn(function()
			character:WaitForChild("Humanoid", 10)
			self:applyHealth(player, true)
		end)
	end)
end

return StatUpgradeService
