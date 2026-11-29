-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local tutorialConfig = require(ReplicatedStorage.src.GameConfiguration.General.tutorialConfig)
local statUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.statUpgradeConfig)

-- Helper Functions
local failed = notificationConfig.Failed

-->
local StatUpgradeService = knit.CreateService({
	Name = "StatUpgradeService",
	Client = {
		Notify = knit.CreateSignal(), -- (notificationData): what a Robux upgrade gave
	},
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
		return failed(`{notificationConfig.Highlight(name)} Maxed!`)
	end
	-- Health only goes as high as their Health Limit allows.
	if level >= self:GetLevelLimit(player, statName) then
		local capName = self.Config.Stats[stat.CappedBy].DisplayName or stat.CappedBy
		return failed(`Upgrade {notificationConfig.Highlight(capName)} First!`)
	end

	-- Free on its tutorial step (tutorialConfig).
	local cost = if self.TutorialService:IsFree(player, `Stat:{statName}`) then tutorialConfig.Price else self.Config.GetCost(statName, level)
	if not self.CashService:CanAfford(player, cost) then
		return failed(`Need {notificationConfig.Cash(cost, "Bad")}!`)
	end

	self.CashService:ManipulatePlayerCash(player, -cost, "Addition", nil, nil, { Type = "Shop", Sku = `{statName} Upgrade`, Detail = `Level - {level + 1}` })
	self:setLevel(player, statName, level + 1)
	return notificationConfig.Succeeded(self:upgradedText(player, statName, level + 1), "Generic")
end

-- The highest level of this stat they can buy right now (Health: what their Health Limit allows).
function StatUpgradeService:GetLevelLimit(player: Player, statName: string): number
	return self.Config.GetLevelLimit(statName, function(other: string)
		return self:GetLevel(player, other)
	end)
end

-- Private Methods
function StatUpgradeService:setLevel(player: Player, statName: string, level: number)
	local stat = self.Config.Stats[statName]
	self.DataService:GetValueObject(player, stat.DataKey):Set(level)
	self:applyMultipliers(player)
	if stat.Kind == "Health" then
		self:applyHealth(player, true)
	end
end

function StatUpgradeService:upgradedText(player: Player, statName: string, level: number): string
	local name = self.Config.Stats[statName].DisplayName or statName
	local shown = self.Config.FormatValue(statName, level, self.DataService:GetValue(player, "BonusHealth"))
	return `{notificationConfig.Highlight(name)} Upgraded! {notificationConfig.Good(shown)}`
end

function StatUpgradeService:applyMultipliers(player: Player)
	for statName, stat in self.Config.Stats do
		if stat.Kind == "Multiplier" then
			player:SetAttribute(`{statName}Multiplier`, self:GetMultiplier(player, statName))
		end
	end
	self.WalkSpeedService:Refresh(player)
end

-- Their max health: their Health level's, plus what Health packs (Robux) added for good (BonusHealth).
function StatUpgradeService:GetMaxHealth(player: Player): number
	local bonus = self.DataService:GetValue(player, "BonusHealth")
	return self:GetBaseHealth(player) + (if typeof(bonus) == "number" then bonus else 0)
end

-- The health from their Health upgrades alone: what Health packs are a share of, so they don't compound.
function StatUpgradeService:GetBaseHealth(player: Player): number
	return self.Config.GetHealth(self:GetLevel(player, "Health"))
end

-- Health packs: amount more max health for good, topped up straight away.
function StatUpgradeService:AddBonusHealth(player: Player, amount: number)
	local value = self.DataService:GetValueObject(player, "BonusHealth")
	if not value or amount <= 0 then
		return
	end
	value:Set((value:Get() or 0) + math.floor(amount))
	self:applyHealth(player, true)
end

-- Their character's max health from their Health level; refill tops them up to it (after buying more).
function StatUpgradeService:applyHealth(player: Player, refill: boolean)
	player:SetAttribute("MaxHealth", self:GetMaxHealth(player)) -- (the Health leaderstat shows it)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local maxHealth = self:GetMaxHealth(player)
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
	self.TutorialService = knit.GetService("TutorialService")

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
