-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.upgradeAlertConfig)
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)
local plotUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.plotUpgradeConfig)
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)

-- Essentials
local player = Players.LocalPlayer

-- What each sign's controller prompt does, and what it says it upgrades.
local upgrades = {
	TreeUpgradeSign = { Object = "Tree", Upgrade = function() knit.GetController("TreeController"):RequestUpgrade() end },
	PlotUpgradeSign = { Object = "Plot", Upgrade = function() knit.GetController("PlotController"):RequestUpgrade() end },
}

-- The signs on your plot, and the cost of the next upgrade each one sells (nil: maxed).
local signs = {
	TreeUpgradeSign = function(plot: Model): number?
		local level = plot:GetAttribute("TreeLevel")
		local nextLevel = typeof(level) == "number" and treesConfig.Levels[level + 1]
		return nextLevel and nextLevel.Cost or nil
	end,
	PlotUpgradeSign = function(plot: Model): number?
		local level = plot:GetAttribute("PlotLevel")
		local nextLevel = typeof(level) == "number" and plotUpgradeConfig.Levels[level + 1]
		return nextLevel and nextLevel.Cost or nil
	end,
}

-->
-- A bobbing "!" (upgradeAlertConfig) over your own Tree Upgrade and Plot Upgrade signs while you can afford their
-- next upgrade.
local UpgradeAlertController = knit.CreateController({
	Name = "UpgradeAlertController",
	Alerts = {}, -- [sign name]: its BillboardGui
	Prompts = {}, -- [sign name]: its controller ProximityPrompt (a controller can't click the sign)
})

-- Private Methods
-- A "!" over that sign (hidden until it's wanted), bobbing for good.
function UpgradeAlertController:make(sign: Model): BillboardGui
	local boxCFrame, boxSize = sign:GetBoundingBox()
	local anchor = Instance.new("Part")
	anchor.Name = "UpgradeAlertSpot"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(boxCFrame.Position + Vector3.new(0, boxSize.Y / 2 + config.Gap + config.Size / 2, 0))
	anchor.Parent = sign

	local gui = Instance.new("BillboardGui")
	gui.Name = "UpgradeAlert"
	gui.Adornee = anchor
	gui.Size = UDim2.fromScale(config.Size, config.Size)
	gui.LightInfluence = 0
	gui.MaxDistance = config.MaxDistance
	gui.Enabled = false
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = config.Image
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	TweenService:Create(
		gui,
		TweenInfo.new(config.Bob.Time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ StudsOffsetWorldSpace = Vector3.new(0, config.Bob.Height, 0) }
	):Play()
	sign.Destroying:Once(function()
		gui:Destroy()
	end)

	-- With a controller: a world prompt to press instead (only on your screen; only while one's connected).
	local upgrade = upgrades[sign.Name]
	if upgrade then
		local settings = gamepadConfig.UpgradePrompt
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ControllerUpgrade"
		prompt.ActionText = settings.ActionText
		prompt.ObjectText = upgrade.Object
		prompt.GamepadKeyCode = settings.Key
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = settings.Distance
		prompt.Enabled = UserInputService.GamepadEnabled
		prompt.Triggered:Connect(upgrade.Upgrade)
		prompt.Parent = anchor
		self.Prompts[sign.Name] = prompt
	end
	return gui
end

function UpgradeAlertController:refresh()
	local plot = self.PlotController:GetPlot()
	local cash = self.DataController:GetValue("Cash") or 0
	for name, nextCost in signs do
		local sign = plot and plot:FindFirstChild(name)
		local alert = self.Alerts[name]
		if alert and (not sign or alert.Adornee == nil or not alert.Adornee:IsDescendantOf(sign)) then
			alert:Destroy() -- (a different plot now)
			alert = nil
			self.Alerts[name] = nil
		end
		if not sign or not sign:IsA("Model") then
			continue
		end
		if not alert then
			alert = self:make(sign)
			self.Alerts[name] = alert
		end
		local cost = nextCost(plot)
		alert.Enabled = cost ~= nil and cash >= cost
		local prompt = self.Prompts[name]
		if prompt and prompt.Parent then
			prompt.Enabled = UserInputService.GamepadEnabled and cost ~= nil
		end
	end
end

-- LifeCycle
function UpgradeAlertController:KnitInit()
	self.PlotController = knit.GetController("PlotController")
	self.DataController = knit.GetController("DataController")
end

function UpgradeAlertController:KnitStart()
	task.spawn(function()
		while true do
			local ok, err = pcall(self.refresh, self)
			if not ok then
				warn(`[UpgradeAlertController] {err}`)
			end
			task.wait(config.CheckInterval)
		end
	end)
end

return UpgradeAlertController
