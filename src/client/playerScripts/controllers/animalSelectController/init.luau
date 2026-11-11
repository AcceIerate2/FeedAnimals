-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)
local config = require(ReplicatedStorage.src.GameConfiguration.General.animalSelectConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer
local notificationSounds = SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("NotificationSounds")

-->
-- Walking up to one of your animals on your plot selects the nearest: it holds still facing you (AnimalController:Hold)
-- with a highlight, and a panel slides in on the left with its name, rarity, $/s and Feed / Equip buttons.
-- Walking away lets it go and slides the panel out.
local AnimalSelectController = knit.CreateController({
	Name = "AnimalSelectController",
	Selected = nil, -- the animal model selected now
	Highlight = nil,
})

-- Public Methods
-- Equip: off your plot and into your hand (AnimalService).
function AnimalSelectController:Equip()
	local animal = self.Selected
	local uid = animal and animal:GetAttribute("AnimalUid")
	if not uid then
		return
	end
	self:select(nil)
	self.AnimalService:Take(uid):andThen(function(response)
		if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
			self.NotificationController:Push(response.NotificationData)
		elseif TypeCheck.table(response) and response.Status then
			soundHandler:play(notificationSounds.Generic, { Parent = SoundService, PlayOver = true })
		end
	end):catch(warn)
end

-- Feed: starts feeding it your Fruits (FeedingService), bite after bite by itself while it follows you; pressing it
-- again (it says Stop then) stops.
function AnimalSelectController:Feed()
	if player:GetAttribute("FeedingUid") then
		self.FeedingService:Stop():catch(warn)
		return
	end
	local animal = self.Selected
	local uid = animal and animal:GetAttribute("AnimalUid")
	if not uid then
		return
	end
	self.FeedingService:Start(uid):andThen(function(response)
		if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
			self.NotificationController:Push(response.NotificationData)
		end
	end):catch(warn)
end

-- The animal you're feeding right now, if it's out on your plot.
function AnimalSelectController:feeding(): Model?
	local uid = player:GetAttribute("FeedingUid")
	if not uid then
		return nil
	end
	for animal in self.AnimalController.Walking do
		if animal:GetAttribute("AnimalUid") == uid and animal.Parent then
			return animal
		end
	end
	return nil
end

-- The Feed button says Stop, in red (config.Panel.StopColors), while you're feeding; back to Feed in its own
-- colours (green, as made in Studio) when you stop.
function AnimalSelectController:refreshFeedButton()
	local button = self.FeedButton
	if not button then
		return
	end
	local feeding = player:GetAttribute("FeedingUid") ~= nil
	local label = button:FindFirstChild("Label")
	if label then
		label.Text = if feeding then "Stop" else "Feed"
	end
	local gradient, depth = button:FindFirstChild("Gradient"), button:FindFirstChild("Depth3D")
	if not gradient or not depth then
		return
	end
	if not self.FeedColors then
		self.FeedColors = { Gradient = gradient.Color, Depth = depth.BackgroundColor3 }
	end
	local stop = config.Panel.StopColors
	gradient.Color = if feeding then stop.Gradient else self.FeedColors.Gradient
	local depthColor = if feeding then stop.Depth else self.FeedColors.Depth
	depth.BackgroundColor3 = depthColor
	local top = depth:FindFirstChild("SquareTop")
	if top then
		top.BackgroundColor3 = depthColor
	end
end

-- Private Methods
-- The panel is made in Studio: StarterGui.AnimalSelect.Panel (a CanvasGroup, so it fades as one) with AnimalName,
-- Rarity and Income labels and Feed / Equip buttons. Where it sits in Studio is where it slides in to.
function AnimalSelectController:setupPanel()
	local panel = player:WaitForChild("PlayerGui"):WaitForChild("AnimalSelect"):WaitForChild("Panel")
	self.Panel = panel
	self.NameLabel = panel:WaitForChild("AnimalName")
	self.RarityLabel = panel:WaitForChild("Rarity")
	self.IncomeLabel = panel:WaitForChild("Income")
	self.WeightLabel = panel:FindFirstChild("Weight")
	self.MutationLabel = panel:FindFirstChild("Mutation")
	self.NameLabel.RichText = true
	self.FeedButton = panel:WaitForChild("Feed")
	self.EquipButton = panel:WaitForChild("Equip")
	self.ShownPosition = panel.Position
	panel.Visible = false
	panel.GroupTransparency = 1

	for button, action in { [self.FeedButton] = "FeedAnimal", [self.EquipButton] = "EquipAnimal" } do
		button:SetAttribute("Type", "Action")
		button:SetAttribute("Action", action)
		button:AddTag("GuiButton")
	end
end

function AnimalSelectController:showPanel(animal: Model)
	local animalId = animal:GetAttribute("AnimalId") or ""
	local mutation = animal:GetAttribute("Mutation") :: string?
	local data = animalsConfig.Animals[animalId]
	if not data then
		return
	end
	-- "Bunny (42%)": how fed it is, in green, next to its name (its mutation has its own line below).
	self.NameLabel.Text = `{data.Name} {feedingConfig.FedText(animal:GetAttribute("Fullness") :: number?)}`
	self.RarityLabel.Text = data.Rarity
	self.RarityLabel.TextColor3 = rarityColors[data.Rarity] or rarityColors.Common
	if self.MutationLabel then
		local key = animalsConfig.MutationOf(mutation)
		self.MutationLabel.Text = if key == "Normal" then "Normal" else animalsConfig.Mutations[key].Name
		self.MutationLabel.TextColor3 = if key == "Normal" then config.Panel.NormalColor else animalsConfig.Mutations[key].Color
	end
	local weight = animal:GetAttribute("Weight") :: number?
	self.IncomeLabel.Text = animalsConfig.IncomeText(animalsConfig.Income(animalId, weight, mutation, animal:GetAttribute("BaseWeight") :: number?))
	if self.WeightLabel then
		self.WeightLabel.Text = animalsConfig.WeightText(animalId, weight)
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

function AnimalSelectController:hidePanel()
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

-- Selects animal (nil to let go of the selected one): it holds still with a highlight and the panel shows.
function AnimalSelectController:select(animal: Model?)
	if animal == self.Selected then
		return
	end
	local previous = self.Selected
	if previous then
		self.AnimalController:Hold(previous, nil)
	end
	if self.Watch then
		self.Watch:Disconnect()
		self.Watch = nil
	end
	if self.Highlight then
		self.Highlight:Destroy()
		self.Highlight = nil
	end
	self.Selected = animal

	if not animal then
		self:hidePanel()
		return
	end
	local character = player.Character
	self.AnimalController:Hold(animal, character and character:FindFirstChild("HumanoidRootPart"))
	local look = config.Highlight
	local highlight = Instance.new("Highlight")
	highlight.FillColor = look.FillColor
	highlight.FillTransparency = look.FillTransparency
	highlight.OutlineColor = look.OutlineColor
	highlight.OutlineTransparency = look.OutlineTransparency
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = animal
	highlight.Parent = animal
	self.Highlight = highlight
	self:showPanel(animal)
	-- As it eats: its size, $/s and how full it is.
	self.Watch = animal:GetAttributeChangedSignal("Fullness"):Connect(function()
		if self.Selected == animal then
			self:showPanel(animal)
		end
	end)
end

-- The nearest of your animals on your plot within reach (keeping the selected one a little further out).
function AnimalSelectController:check()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local plot = self.PlotController:GetPlot()
	if not root or not humanoid or humanoid.Health <= 0 or not plot then
		self:select(nil)
		return
	end

	-- While you're feeding one, it stays selected wherever it is (it's following you).
	local feeding = self:feeding()
	if feeding then
		self:select(feeding)
		return
	end

	local selected = self.Selected
	if selected and (not selected.Parent or (selected:GetPivot().Position - root.Position).Magnitude > config.KeepRadius) then
		selected = nil
	end
	local nearest, nearestDistance = selected, if selected then (selected:GetPivot().Position - root.Position).Magnitude else config.SelectRadius
	for animal in self.AnimalController.Walking do
		if animal.Parent and animal:IsDescendantOf(plot) and animal ~= selected then
			local distance = (animal:GetPivot().Position - root.Position).Magnitude
			if distance < nearestDistance then
				nearest, nearestDistance = animal, distance
			end
		end
	end
	self:select(nearest)
end

-- LifeCycle
function AnimalSelectController:KnitInit()
	self.AnimalService = knit.GetService("AnimalService")
	self.FeedingService = knit.GetService("FeedingService")
	self.AnimalController = knit.GetController("AnimalController")
	self.PlotController = knit.GetController("PlotController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
end

function AnimalSelectController:KnitStart()
	task.spawn(function()
		player:WaitForChild("ClientReady") -- the button system is listening
		self:setupPanel()
		self.ButtonsController:Link(self.FeedButton)
		self.ButtonsController:Link(self.EquipButton)
		self:refreshFeedButton()
		player:GetAttributeChangedSignal("FeedingUid"):Connect(function()
			self:refreshFeedButton()
			-- Done feeding: let it go, so the next look picks the nearest again (and holds it still).
			if not player:GetAttribute("FeedingUid") then
				self:select(nil)
			end
		end)
		-- Why it stopped by itself (out of Fruits, fully fed, left the plot).
		self.FeedingService.Stopped:Connect(function(notificationData)
			if TypeCheck.table(notificationData) then
				self.NotificationController:Push(notificationData)
			end
		end)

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

return AnimalSelectController
