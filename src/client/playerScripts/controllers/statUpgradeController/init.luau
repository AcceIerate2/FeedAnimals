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
function StatUpgradeController:levelOf(statName: string): number
	return self.DataController:GetValue(self.Config.Stats[statName].DataKey) or 1
end

function StatUpgradeController:refreshRow(statName: string)
	local row = self.Rows[statName]
	local stat = self.Config.Stats[statName]
	local level = self:levelOf(statName)
	local maxed = level >= stat.MaxLevel
	-- Health past what their Max Health allows: locked until they upgrade Max Health.
	local locked = not maxed and level >= self.Config.GetLevelLimit(statName, function(other)
		return self:levelOf(other)
	end)

	local stats = row.Stats
	stats.Level.Current.Text = tostring(level)
	stats.Level.Next.Text = if maxed then "MAX" else tostring(level + 1)
	stats.Stat.Current.Text = self.Config.FormatValue(statName, level)
	stats.Stat.Next.Text = if maxed then "MAX" else self.Config.FormatValue(statName, level + 1)
	local total = row:FindFirstChild("Total")
	if total then
		total.Value.Text = self.Config.FormatValue(statName, level)
	end

	row.Upgrade.Label.Text = if maxed then "Maxed" elseif locked then "Locked" else "Upgrade"
	if maxed then
		row.Price.Text = "MAX"
		row.Price.TextColor3 = affordColor
		return
	end
	if locked then
		row.Price.Text = `Need {self.Config.Stats[stat.CappedBy].DisplayName or stat.CappedBy}`
		row.Price.TextColor3 = tooPoorColor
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
				-- Max Health also unlocks more Health, so every row refreshes.
				self:refreshAll()
			end)
		end

		self.DataController:GetValueChangedSignal("Cash"):Connect(function()
			self:refreshAll()
		end)
	end)
end

return StatUpgradeController
