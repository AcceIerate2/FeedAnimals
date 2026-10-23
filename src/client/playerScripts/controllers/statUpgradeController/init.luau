-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local statUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.statUpgradeConfig)

-- Essentials
local player = Players.LocalPlayer
local affordColor = Color3.fromRGB(89, 255, 31)
local tooPoorColor = Color3.fromRGB(255, 63, 69)
local formatMultiplier = statUpgradeConfig.FormatMultiplier

-->
local StatUpgradeController = knit.CreateController({
	Name = "StatUpgradeController",
	Config = statUpgradeConfig,
	Rows = {}, -- [statName]: the stat's row in the Upgrade panel
})

-- Public Methods
function StatUpgradeController:Upgrade(statName: string)
	self.StatUpgradeService
		:Upgrade(statName)
		:andThen(function(response)
			if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
				self.NotificationController:Push(response.NotificationData)
			end
		end)
		:catch(warn)
end

-- Private Methods
function StatUpgradeController:refreshRow(statName: string)
	local row = self.Rows[statName]
	local stat = self.Config.Stats[statName]
	local level = self.DataController:GetValue(stat.DataKey) or 1
	local maxed = level >= stat.MaxLevel
	local multiplier = self.Config.GetMultiplier(statName, level)

	local stats = row.Stats
	stats.Level.Current.Text = tostring(level)
	stats.Level.Next.Text = if maxed then "MAX" else tostring(level + 1)
	stats.Stat.Current.Text = formatMultiplier(multiplier)
	stats.Stat.Next.Text = if maxed then "MAX" else formatMultiplier(self.Config.GetMultiplier(statName, level + 1))
	local total = row:FindFirstChild("Total")
	if total then
		total.Value.Text = formatMultiplier(multiplier)
	end

	row.Upgrade.Label.Text = if maxed then "Maxed" else "Upgrade"
	if maxed then
		row.Price.Text = "MAX"
		row.Price.TextColor3 = affordColor
		return
	end
	local cost = self.Config.GetCost(statName, level)
	row.Price.Text = `${NumberShortner(cost)}`
	row.Price.TextColor3 = if (self.DataController:GetValue("Cash") or 0) >= cost then affordColor else tooPoorColor
end

function StatUpgradeController:refreshAll()
	for statName in self.Rows do
		self:refreshRow(statName)
	end
end

-- LifeCycle
function StatUpgradeController:KnitInit()
	self.StatUpgradeService = knit.GetService("StatUpgradeService")
	self.NotificationController = knit.GetController("NotificationController")
	self.DataController = knit.GetController("DataController")
end

function StatUpgradeController:KnitStart()
	task.spawn(function()
		local content = player:WaitForChild("PlayerGui"):WaitForChild("Panels"):WaitForChild("Upgrade"):WaitForChild("Content")
		for statName, stat in self.Config.Stats do
			self.Rows[statName] = content:WaitForChild(statName)
			self:refreshRow(statName)
			self.DataController:GetValueChangedSignal(stat.DataKey):Connect(function()
				self:refreshRow(statName)
			end)
		end

		self.DataController:GetValueChangedSignal("Cash"):Connect(function()
			self:refreshAll()
		end)
	end)
end

return StatUpgradeController
