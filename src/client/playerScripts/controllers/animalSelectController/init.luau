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
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)
local tutorialConfig = require(ReplicatedStorage.src.GameConfiguration.General.tutorialConfig)
local config = require(ReplicatedStorage.src.GameConfiguration.General.animalSelectConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer
local notificationSounds = SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("NotificationSounds")

-- Helper Functions
-- How far point is from the animal's body (flat, from the edge of its box; 0 inside it).
local function bodyDistance(animal: Model, point: Vector3): number
	local boxCFrame, boxSize = animal:GetBoundingBox()
	local relative = boxCFrame:PointToObjectSpace(point)
	local x = math.max(math.abs(relative.X) - boxSize.X / 2, 0)
	local z = math.max(math.abs(relative.Z) - boxSize.Z / 2, 0)
	return math.sqrt(x * x + z * z)
end

-->
-- Walking into one of your animals on your plot (touching it) selects it: it holds still facing you (AnimalController:Hold)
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

-- Close (the panel's X): lets go of it and hides the panel, which stays closed for that animal until you walk
-- away from it (past KeepDistance); others nearby still open it. Closing while you're feeding it stops feeding too
-- (it follows you, so you'd never get far enough to bring its Stop button back).
function AnimalSelectController:Close()
	local animal = self.Selected
	if not animal then
		return
	end
	self.Dismissed = animal
	if player:GetAttribute("FeedingUid") then
		self.FeedingService:Stop():catch(warn)
	end
	self:select(nil)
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

-- Feed from the Pets menu (an animal's row in SideFrames.Animals): no need to find it among a crowd of big animals on
-- the plot. Starts feeding that one (it comes to you and follows you while it eats), closes the menu, and shows its
-- panel (with Stop) as if you'd walked up to it.
function AnimalSelectController:FeedFromList(uid: string)
	if typeof(uid) ~= "string" then
		return
	end
	local function start()
		self.FeedingService:Start(uid):andThen(function(response)
			if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
				self.NotificationController:Push(response.NotificationData)
			end
			if TypeCheck.table(response) and response.Status then
				knit.GetController("SideFrameController"):Close()
				for animal in self.AnimalController.Walking do
					if animal:GetAttribute("AnimalUid") == uid and animal.Parent then
						self.Dismissed = nil
						self:select(animal)
						break
					end
				end
			end
		end):catch(warn)
	end
	if player:GetAttribute("FeedingUid") then
		self.FeedingService:Stop():andThen(start):catch(warn)
	else
		start()
	end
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
-- The panel is made in Studio: StarterGui.AnimalSelect.Panel (a CanvasGroup, so it fades as one), styled like the
-- Eggs side frame (navy with studs). Top to bottom: Header (tan strip) with AnimalName; Rarity (its mutation and
-- rarity, each in its colour); the Income and Weight lines (an Icon and a Value); FeedBar (Fill with its Gradient
-- and Shine, Value = the percent) with the apple Icon; Status; and the Equip / Feed buttons. Where it sits in Studio
-- is where it slides in to.
-- It sits in AnimalSelect.Holder (a see-through frame that slides in and out), next to CloseGroup: the X, on the
-- panel's top right corner, hanging off it (the panel clips what's outside it, so the X can't go in there). Both
-- fade together.
function AnimalSelectController:setupPanel()
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("AnimalSelect")
	local holder = gui:WaitForChild("Holder")
	local panel = holder:WaitForChild("Panel")
	local closeGroup = holder:FindFirstChild("CloseGroup")
	self.Holder = holder
	self.Panel = panel
	self.Faders = { panel, closeGroup }
	self.NameLabel = panel:WaitForChild("Header"):WaitForChild("AnimalName")
	self.RarityLabel = panel:WaitForChild("Rarity")
	self.IncomeLine = panel:WaitForChild("Income")
	self.WeightLine = panel:WaitForChild("Weight")
	self.Bar = panel:WaitForChild("FeedBar")
	self.Fill = self.Bar:WaitForChild("Fill")
	self.Shine = self.Fill:WaitForChild("Shine")
	self.StatusLabel = panel:WaitForChild("Status")
	self.FeedButton = panel:WaitForChild("Feed")
	self.EquipButton = panel:WaitForChild("Equip")
	self.ShownPosition = holder.Position
	holder.Visible = false
	self:fade(1)

	self.CloseButton = closeGroup and closeGroup:FindFirstChild("Close")
	local actions = { [self.FeedButton] = "FeedAnimal", [self.EquipButton] = "EquipAnimal" }
	if self.CloseButton then
		actions[self.CloseButton] = "CloseAnimalPanel"
	end
	-- Controller buttons for the main ones (gamepadConfig), set before they're linked.
	local keys = { [self.FeedButton] = gamepadConfig.Keys.Feed, [self.EquipButton] = gamepadConfig.Keys.Return }
	if self.CloseButton then
		keys[self.CloseButton] = gamepadConfig.Keys.Close
	end
	for button, action in actions do
		button:SetAttribute("Type", "Action")
		button:SetAttribute("Action", action)
		if keys[button] then
			button:SetAttribute("KeycodeName", keys[button].Name)
			button:AddTag("GamepadLinked")
		end
		button:AddTag("GuiButton")
	end
end

local function colored(text: string, color: Color3): string
	return `<font color="#{color:ToHex()}">{text}</font>`
end

-- Everything on the panel for animal: who it is, what it earns and weighs now and fully fed, and how fed it is.
function AnimalSelectController:fillPanel(animal: Model)
	local animalId = animal:GetAttribute("AnimalId") or ""
	local mutation = animal:GetAttribute("Mutation") :: string?
	local data = animalsConfig.Animals[animalId]
	if not data then
		return
	end
	local info = config.FeedInfo
	local weight = (animal:GetAttribute("Weight") :: number?) or 1
	local base = (animal:GetAttribute("BaseWeight") :: number?) or weight
	local fullness = math.clamp((animal:GetAttribute("Fullness") :: number?) or 0, 0, 1)
	local maxFruits = feedingConfig.MaxFruits(animalId, base, mutation)
	local fed = math.min(math.round(fullness * maxFruits), maxFruits)
	local full = fullness >= 1

	-- "Gold Common": its mutation (only if it has one) and rarity, each in its own colour.
	self.NameLabel.Text = data.Name
	local rarity = colored(data.Rarity, rarityColors[data.Rarity] or rarityColors.Common)
	local key = animalsConfig.MutationOf(mutation)
	local mutationData = animalsConfig.Mutations[key]
	self.RarityLabel.Text = if key == "Normal" then rarity else `{colored(mutationData.Name, mutationData.Color)} {rarity}`

	-- Its $/s and size right now (the bar shows how much more it can grow).
	self.IncomeLine.Value.Text = animalsConfig.IncomeText(animalsConfig.Income(animalId, weight, mutation, base))
	self.WeightLine.Value.Text = animalsConfig.WeightText(animalId, weight)

	-- The bar: slides to its new fullness (straight there for a newly picked animal), gold once full.
	self.Fill.Gradient.Color = if full then info.FullGradient else info.GrowingGradient
	self.Bar.Value.Text = `{math.floor(fullness * 100)}%`
	local size = UDim2.fromScale(fullness, 1)
	if self.BarAnimal == animal then
		TweenService:Create(self.Fill, TweenInfo.new(info.BarTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = size }):Play()
	else
		self.Fill.Size = size
		self.BarAnimal = animal
	end

	-- What's going on, in a few words.
	local feeding = player:GetAttribute("FeedingUid") == animal:GetAttribute("AnimalUid")
	-- Fruits it still needs (on the tutorial's feed step, FillWith fill it right up, like FeedingService).
	local fillWith = self:tutorialFill()
	local needed = if fillWith then math.ceil((1 - fullness) * fillWith - 1e-6) else maxFruits - fed
	local fruits = self:fruits()
	local fruitName = treesConfig.Currency.Name
	local status
	if full then
		status = colored("Fully Fed!", info.FullColor)
	elseif feeding then
		local eat = colored("Eating!", info.EatColor)
		if fruits < needed then
			status = `{eat} {colored(NumberShortner(fruits), info.GrowColor)} {fruitName} Left`
		else
			local seconds = math.ceil(needed / feedingConfig.EatPerSecond(animalId, mutation))
			status = `{eat} Full In {colored(`{seconds}s`, info.GrowColor)}`
		end
	elseif fruits <= 0 then
		status = colored(`Out Of {fruitName}!`, info.WarnColor)
	else
		status = `Needs {colored(NumberShortner(needed), info.GrowColor)} {fruitName}`
	end
	self.StatusLabel.Text = status
	self.Eating = feeding and not full
end

-- The tutorial's FillWith while you're on its feed step (tutorialConfig), else nil.
function AnimalSelectController:tutorialFill(): number?
	if self.DataController:GetValue("TutorialDone") then
		return nil
	end
	local step = tutorialConfig.Steps[self.DataController:GetValue("TutorialStep") or 1]
	return if step and step.Goal == "Feed" then step.FillWith else nil
end

-- How many Fruits you have.
function AnimalSelectController:fruits(): number
	local saved = self.DataController:GetValue("Fruits")
	return if typeof(saved) == "number" then saved else 0
end

-- The highlight sweeping across the bar's fill while it's eating.
function AnimalSelectController:updateShine()
	local shine = self.Shine
	if not shine then
		return
	end
	shine.Visible = self.Eating == true and self.Selected ~= nil
	if shine.Visible then
		local t = (os.clock() / config.FeedInfo.ShineTime) % 1
		shine.Position = UDim2.fromScale(-shine.Size.X.Scale + t * (1 + shine.Size.X.Scale), 0)
	end
end

function AnimalSelectController:showPanel(animal: Model)
	if not animalsConfig.Animals[animal:GetAttribute("AnimalId") or ""] then
		return
	end
	self:fillPanel(animal)

	local holder = self.Holder
	local panelConfig = config.Panel
	if not holder.Visible then
		holder.Position = self.ShownPosition - UDim2.fromOffset(panelConfig.SlideOffset, 0)
		self:fade(1)
		holder.Visible = true
	end
	local info = TweenInfo.new(panelConfig.ShowTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(holder, info, { Position = self.ShownPosition }):Play()
	self:fade(0, info)
end

-- The panel and its X fading together (at once without info).
function AnimalSelectController:fade(transparency: number, info: TweenInfo?)
	for _, group in self.Faders do
		if info then
			TweenService:Create(group, info, { GroupTransparency = transparency }):Play()
		else
			group.GroupTransparency = transparency
		end
	end
end

function AnimalSelectController:hidePanel()
	local holder = self.Holder
	local panelConfig = config.Panel
	local info = TweenInfo.new(panelConfig.HideTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local tween = TweenService:Create(holder, info, { Position = self.ShownPosition - UDim2.fromOffset(panelConfig.SlideOffset, 0) })
	tween:Play()
	self:fade(1, info)
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and not self.Selected then
			holder.Visible = false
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
	self.BarAnimal = nil -- a newly picked one's bar starts where it is, no slide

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
		self:refreshPanel()
	end)
end

-- The selected animal's info again (it ate, your Fruits changed, you started or stopped feeding).
function AnimalSelectController:refreshPanel()
	local animal = self.Selected
	if animal and animal.Parent then
		self:fillPanel(animal)
	end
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

	-- One you closed stays closed until you've walked away from it.
	local dismissed = self.Dismissed
	if dismissed and (not dismissed.Parent or bodyDistance(dismissed, root.Position) > config.KeepDistance) then
		self.Dismissed = nil
		dismissed = nil
	end

	-- While you're feeding one, it stays selected wherever it is (it's following you).
	local feeding = self:feeding()
	if feeding and feeding ~= dismissed then
		self:select(feeding)
		return
	end

	-- The one you've got stays until you walk away from it; a new one only when you touch it (the closest you're
	-- touching, if it's closer than the one you've got).
	local selected = self.Selected
	local selectedDistance = selected and selected.Parent and bodyDistance(selected, root.Position)
	if selected and (not selectedDistance or selectedDistance > config.KeepDistance) then
		selected, selectedDistance = nil, nil
	end
	local nearest = selected
	local nearestDistance = math.min(selectedDistance or math.huge, config.TouchDistance)
	for animal in self.AnimalController.Walking do
		if animal.Parent and animal:IsDescendantOf(plot) and animal ~= selected and animal ~= dismissed then
			local distance = bodyDistance(animal, root.Position)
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
	self.DataController = knit.GetController("DataController")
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
		if self.CloseButton then
			self.ButtonsController:Link(self.CloseButton)
		end
		self:refreshFeedButton()
		self.DataController:GetValueChangedSignal("Fruits"):Connect(function()
			self:refreshPanel()
		end)
		player:GetAttributeChangedSignal("FeedingUid"):Connect(function()
			self:refreshFeedButton()
			self:refreshPanel()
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
			self:updateShine()
			elapsed += deltaTime
			if elapsed >= config.CheckInterval then
				elapsed = 0
				self:check()
			end
		end)
	end)
end

return AnimalSelectController
