-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local beesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beesConfig)
local config = require(ReplicatedStorage.src.GameConfiguration.General.beeSelectConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer
local notificationSounds = SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("NotificationSounds")

-->
-- Walking up to one of your bees on your plot selects the nearest: it holds still facing you (BeeController:Hold)
-- with a highlight, and a panel slides in on the left with its name, rarity, $/s and Feed / Equip buttons.
-- Walking away lets it go and slides the panel out.
local BeeSelectController = knit.CreateController({
	Name = "BeeSelectController",
	Selected = nil, -- the bee model selected now
	Highlight = nil,
})

-- Public Methods
-- Equip: off your plot and into your hand (BeeService).
function BeeSelectController:Equip()
	local bee = self.Selected
	local uid = bee and bee:GetAttribute("BeeUid")
	if not uid then
		return
	end
	self:select(nil)
	self.BeeService:Take(uid):andThen(function(response)
		if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
			self.NotificationController:Push(response.NotificationData)
		elseif TypeCheck.table(response) and response.Status then
			soundHandler:play(notificationSounds.Generic, { Parent = SoundService, PlayOver = true })
		end
	end):catch(warn)
end

function BeeSelectController:Feed()
	if config.FeedComingSoon then
		self.NotificationController:Push({
			Message = "Feeding is coming soon!",
			Color = Color3.new(1, 1, 1),
			Sound = notificationSounds.Generic,
		})
	end
end

-- Private Methods
-- The panel is made in Studio: StarterGui.BeeSelect.Panel (a CanvasGroup, so it fades as one) with BeeName,
-- Rarity and Income labels and Feed / Equip buttons. Where it sits in Studio is where it slides in to.
function BeeSelectController:setupPanel()
	local panel = player:WaitForChild("PlayerGui"):WaitForChild("BeeSelect"):WaitForChild("Panel")
	self.Panel = panel
	self.NameLabel = panel:WaitForChild("BeeName")
	self.RarityLabel = panel:WaitForChild("Rarity")
	self.IncomeLabel = panel:WaitForChild("Income")
	self.WeightLabel = panel:FindFirstChild("Weight")
	self.FeedButton = panel:WaitForChild("Feed")
	self.EquipButton = panel:WaitForChild("Equip")
	self.ShownPosition = panel.Position
	panel.Visible = false
	panel.GroupTransparency = 1

	for button, action in { [self.FeedButton] = "FeedBee", [self.EquipButton] = "EquipBee" } do
		button:SetAttribute("Type", "Action")
		button:SetAttribute("Action", action)
		button:AddTag("GuiButton")
	end
end

function BeeSelectController:showPanel(bee: Model)
	local data = beesConfig.Bees[bee.Name]
	if not data then
		return
	end
	self.NameLabel.Text = data.Name
	self.RarityLabel.Text = data.Rarity
	self.RarityLabel.TextColor3 = rarityColors[data.Rarity] or rarityColors.Common
	local weight = bee:GetAttribute("Weight") :: number?
	self.IncomeLabel.Text = `${NumberShortner(beesConfig.Income(bee.Name, weight))}/s`
	if self.WeightLabel then
		self.WeightLabel.Text = beesConfig.WeightText(bee.Name, weight)
	end

	local panel = self.Panel
	local panelConfig = config.Panel
	if not panel.Visible then
		panel.Position = self.ShownPosition - UDim2.fromOffset(panelConfig.SlideOffset, 0)
		panel.GroupTransparency = 1
		panel.Visible = true
	end
	local info = TweenInfo.new(panelConfig.ShowTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(panel, info, { Position = self.ShownPosition, GroupTransparency = 0 }):Play()
end

function BeeSelectController:hidePanel()
	local panel = self.Panel
	local panelConfig = config.Panel
	local tween = TweenService:Create(
		panel,
		TweenInfo.new(panelConfig.HideTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = self.ShownPosition - UDim2.fromOffset(panelConfig.SlideOffset, 0), GroupTransparency = 1 }
	)
	tween:Play()
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and not self.Selected then
			panel.Visible = false
		end
	end)
end

-- Selects bee (nil to let go of the selected one): it holds still with a highlight and the panel shows.
function BeeSelectController:select(bee: Model?)
	if bee == self.Selected then
		return
	end
	local previous = self.Selected
	if previous then
		self.BeeController:Hold(previous, nil)
	end
	if self.Highlight then
		self.Highlight:Destroy()
		self.Highlight = nil
	end
	self.Selected = bee

	if not bee then
		self:hidePanel()
		return
	end
	local character = player.Character
	self.BeeController:Hold(bee, character and character:FindFirstChild("HumanoidRootPart"))
	local look = config.Highlight
	local highlight = Instance.new("Highlight")
	highlight.FillColor = look.FillColor
	highlight.FillTransparency = look.FillTransparency
	highlight.OutlineColor = look.OutlineColor
	highlight.OutlineTransparency = look.OutlineTransparency
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = bee
	highlight.Parent = bee
	self.Highlight = highlight
	self:showPanel(bee)
end

-- The nearest of your bees on your plot within reach (keeping the selected one a little further out).
function BeeSelectController:check()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local plot = self.PlotController:GetPlot()
	if not root or not humanoid or humanoid.Health <= 0 or not plot then
		self:select(nil)
		return
	end

	local selected = self.Selected
	if selected and (not selected.Parent or (selected:GetPivot().Position - root.Position).Magnitude > config.KeepRadius) then
		selected = nil
	end
	local nearest, nearestDistance = selected, if selected then (selected:GetPivot().Position - root.Position).Magnitude else config.SelectRadius
	for bee in self.BeeController.Flying do
		if bee.Parent and bee:IsDescendantOf(plot) and bee ~= selected then
			local distance = (bee:GetPivot().Position - root.Position).Magnitude
			if distance < nearestDistance then
				nearest, nearestDistance = bee, distance
			end
		end
	end
	self:select(nearest)
end

-- LifeCycle
function BeeSelectController:KnitInit()
	self.BeeService = knit.GetService("BeeService")
	self.BeeController = knit.GetController("BeeController")
	self.PlotController = knit.GetController("PlotController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
end

function BeeSelectController:KnitStart()
	task.spawn(function()
		player:WaitForChild("ClientReady") -- the button system is listening
		self:setupPanel()
		self.ButtonsController:Link(self.FeedButton)
		self.ButtonsController:Link(self.EquipButton)

		local elapsed = 0
		RunService.Heartbeat:Connect(function(deltaTime: number)
			elapsed += deltaTime
			if elapsed >= config.CheckInterval then
				elapsed = 0
				self:check()
			end
		end)
	end)
end

return BeeSelectController
