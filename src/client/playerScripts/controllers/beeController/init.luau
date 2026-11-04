-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local beeEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.beeEffectsConfig)
local beesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beesConfig)
local plotUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.plotUpgradeConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer
local beeAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Bees")
local flyConfig = beesConfig.Plot
local random = Random.new()
local earnedPopup = beeEffectsConfig.EarnedPopup
local collectEffect = beeEffectsConfig.CollectEffect
local infoLabel = beeEffectsConfig.InfoLabel

-- Helper Functions
local function colorHex(color: Color3): string
	return string.format("#%02X%02X%02X", color.R * 255, color.G * 255, color.B * 255)
end

-- Shows the response's notification (a failure, like a full plot). Returns whether it went through.
local function respond(notificationController, response): boolean
	if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
		notificationController:Push(response.NotificationData)
	end
	return TypeCheck.table(response) and response.Status == true
end

local function colorButton(button: GuiButton, gradient: ColorSequence, depth: Color3)
	button.Gradient.Color = gradient
	button.Depth3D.BackgroundColor3 = depth
	button.Depth3D.SquareTop.BackgroundColor3 = depth
end

-->
-- Bees on plots flying around (each client moves them itself: wander to a spot, hover a moment, pick
-- another), bee tools (clicking puts the bee out on your plot), and the Bees side frame: the bees out on your
-- plot (Unequip puts one back in your hotbar), Equip Best and more slots.
local BeeController = knit.CreateController({
	Name = "BeeController",
	Flying = {}, -- [bee model]: its flight state
	Rows = {}, -- [uid]: its row in the Bees frame
	ButtonColors = {}, -- [cash button TouchPart]: its own colour, to snap back to
	ButtonFlashes = {}, -- [cash button TouchPart]: its latest darkening (a quick second collect restarts it)
})

-- Public Methods
-- Putting a bee out says "<Name> Placed!" (its name in its rarity colour); taking one off is quiet (the
-- button's own click is enough).
function BeeController:SetActive(uid: string, active: boolean, spot: Vector3?)
	local saved = (self.DataController:GetValue("Bees") or {})[uid]
	local bee = saved and beesConfig.Bees[saved.Bee]
	self.BeeService:SetActive(uid, active, spot):andThen(function(response)
		if respond(self.NotificationController, response) and active and bee then
			local color = colorHex(rarityColors[bee.Rarity] or rarityColors.Common)
			self.NotificationController:Push({
				Message = `<font color="{color}">{bee.Name}</font> Placed!`,
				Color = Color3.new(1, 1, 1),
				Sound = SoundService.src.Sfx.NotificationSounds.Generic,
			})
		end
	end):catch(warn)
end

function BeeController:Toggle(uid: string)
	local bee = (self.DataController:GetValue("Bees") or {})[uid]
	if bee then
		self:SetActive(uid, not bee.Active)
	end
end

-- Stops a bee on your plot where it is, turning to face holder (a part, like your character's root), until
-- it's let go (holder nil): then it carries on flying around. For BeeSelectController.
function BeeController:Hold(bee: Model, holder: BasePart?)
	local state = self.Flying[bee]
	if state then
		state.HeldBy = holder
		if not holder then
			state.PauseLeft = random:NextNumber(flyConfig.PauseTime.Min, flyConfig.PauseTime.Max)
		end
	end
end

function BeeController:EquipBest()
	self.BeeService:EquipBest():andThen(function(response)
		if respond(self.NotificationController, response) then
			soundHandler:play(SoundService.src.Sfx.NotificationSounds.Generic, { Parent = SoundService, PlayOver = true })
		end
	end):catch(warn)
end

-- Private Methods
-- Flying ----------------------------------------------------------------------------------------------------

function BeeController:addBee(bee: Instance)
	if not bee:IsA("Model") or self.Flying[bee] then
		return
	end
	local center, half = bee:GetAttribute("AreaCenter"), bee:GetAttribute("AreaHalf")
	if typeof(center) ~= "Vector3" or typeof(half) ~= "Vector2" then
		return
	end
	local pivot = bee:GetPivot()
	local _, yaw = pivot:ToOrientation()
	self.Flying[bee] = {
		Area = { Center = center, Half = half },
		Height = bee:GetAttribute("FlyHeight") or flyConfig.HoverHeight,
		Position = pivot.Position,
		Yaw = yaw,
		Target = nil,
		-- Just out of its egg or put out from the hotbar: off it goes, up to its flying height.
		PauseLeft = if bee:GetAttribute("FlyOut") then 0 else random:NextNumber(0, flyConfig.PauseTime.Max),
	}
	if bee:GetAttribute("FlyOut") then
		self:pickTarget(self.Flying[bee])
	end
	self:showInfo(bee)
end

-- Over it: its name, its rarity (in the rarity's colour) and what it earns a second, stacked top to bottom.
function BeeController:showInfo(bee: Model)
	local config = beesConfig.Bees[bee.Name]
	local root = bee.PrimaryPart or bee:FindFirstChildWhichIsA("BasePart", true)
	if not config or not root then
		return
	end
	local boxCFrame, boxSize = bee:GetBoundingBox()
	local attachment = Instance.new("Attachment")
	attachment.Name = "InfoLabel"
	attachment.Position = root.CFrame:PointToObjectSpace(boxCFrame.Position + Vector3.new(0, boxSize.Y / 2, 0))
	local gui = Instance.new("BillboardGui")
	gui.Size = infoLabel.Size
	gui.StudsOffsetWorldSpace = Vector3.new(0, infoLabel.Size.Y.Scale / 2, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = infoLabel.MaxDistance
	gui.Adornee = attachment

	local lines = {
		{ Text = config.Name, Color = infoLabel.NameColor, Height = infoLabel.Lines.Name },
		{ Text = config.Rarity, Color = rarityColors[config.Rarity] or rarityColors.Common, Height = infoLabel.Lines.Rarity },
		{
			Text = `${NumberShortner(beesConfig.Income(bee.Name, bee:GetAttribute("Weight") :: number?))}/s`,
			Color = infoLabel.IncomeColor,
			Height = infoLabel.Lines.Income,
		},
	}
	local top = 0
	for _, line in lines do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, top)
		label.Size = UDim2.fromScale(1, line.Height)
		label.FontFace = infoLabel.Font
		label.TextScaled = true
		label.TextColor3 = line.Color
		label.Text = line.Text
		local outline = Instance.new("UIStroke")
		outline.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
		outline.Thickness = infoLabel.Outline
		outline.Parent = label
		label.Parent = gui
		top += line.Height
	end
	gui.Parent = attachment
	attachment.Parent = root
end

function BeeController:pickTarget(state)
	state.Target = PlotArea.RandomPoint(state.Area, flyConfig.EdgeMargin, random) + Vector3.new(0, state.Height, 0)
end

function BeeController:fly(bee: Model, state, deltaTime: number)
	-- Held (you've walked up to it): it stays where it is, turning to face you.
	if state.HeldBy then
		local look = (state.HeldBy.Position - state.Position) * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.1 then
			local heading = math.atan2(-look.X, -look.Z)
			local turn = (heading - state.Yaw + math.pi) % (math.pi * 2) - math.pi
			state.Yaw += turn * math.min(flyConfig.TurnSpeed * deltaTime, 1)
		end
		bee:PivotTo(CFrame.new(state.Position) * CFrame.Angles(0, state.Yaw, 0))
		return
	end

	if state.PauseLeft > 0 then
		state.PauseLeft -= deltaTime
		if state.PauseLeft <= 0 then
			self:pickTarget(state)
		end
		return
	end

	local toTarget = state.Target - state.Position
	local distance = toTarget.Magnitude
	if distance < 0.5 then
		state.PauseLeft = random:NextNumber(flyConfig.PauseTime.Min, flyConfig.PauseTime.Max)
		return
	end

	-- Turns toward where it's going while easing in and out of each flight.
	local heading = math.atan2(-toTarget.X, -toTarget.Z)
	local turn = (heading - state.Yaw + math.pi) % (math.pi * 2) - math.pi
	state.Yaw += turn * math.min(flyConfig.TurnSpeed * deltaTime, 1)
	local speed = flyConfig.Speed * math.clamp(distance / 2, 0.25, 1) * math.clamp(1 - math.abs(turn) / math.pi, 0.3, 1)
	state.Position += toTarget.Unit * math.min(speed * deltaTime, distance)
	bee:PivotTo(CFrame.new(state.Position) * CFrame.Angles(0, state.Yaw, 0))
end

function BeeController:step(deltaTime: number)
	local camera = workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position
	for bee, state in self.Flying do
		if not bee.Parent then
			self.Flying[bee] = nil
		elseif not cameraPosition or (state.Position - cameraPosition).Magnitude <= flyConfig.MaxMoveDistance then
			self:fly(bee, state, deltaTime)
		end
	end
end

-- "+$5" rising off a bee as it earns, like ClimbForAnimals' cash flow popups.
function BeeController:showEarned(bee: Model, amount: number)
	local camera = workspace.CurrentCamera
	local boxCFrame, boxSize = bee:GetBoundingBox()
	local _, onScreen = camera:WorldToViewportPoint(boxCFrame.Position)
	local root = bee.PrimaryPart or bee:FindFirstChildWhichIsA("BasePart", true)
	if not onScreen or not root then
		return
	end

	local popup = earnedPopup
	local attachment = Instance.new("Attachment")
	attachment.Name = "CashIncrease"
	attachment.Position = root.CFrame:PointToObjectSpace(boxCFrame.Position)
	local gui = Instance.new("BillboardGui")
	gui.Size = popup.Size
	gui.LightInfluence = 0
	gui.MaxDistance = popup.MaxDistance
	gui.AlwaysOnTop = true
	gui.Adornee = attachment
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = popup.Font
	label.TextScaled = true
	label.TextColor3 = popup.Color
	label.Text = `+${NumberShortner(math.round(amount))}`
	local outline = Instance.new("UIStroke")
	outline.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	outline.Thickness = popup.Outline
	outline.Parent = label
	label.Parent = gui
	gui.Parent = attachment
	attachment.Parent = root

	-- Rises from the middle of the bee to just over it, fading out on the way.
	local top = root.CFrame:PointToObjectSpace(boxCFrame.Position + Vector3.new(0, boxSize.Y / 2 + popup.Rise, 0))
	TweenService:Create(attachment, TweenInfo.new(popup.Duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = top,
	}):Play()
	local fade = TweenInfo.new(popup.Duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(outline, fade, { Transparency = 1 }):Play()
	Debris:AddItem(attachment, popup.Duration + 0.1)
end

function BeeController:onEarned(earned: { [string]: number })
	for bee in self.Flying do
		local amount = earned[bee:GetAttribute("BeeUid")]
		if amount and amount > 0 then
			self:showEarned(bee, amount)
		end
	end
end

-- Bees frame ------------------------------------------------------------------------------------------------

-- Animal1 (equipped) and Animal4 (not) are the samples: one row template, and the two Equip button looks.
function BeeController:setupFrame()
	local frame = player:WaitForChild("PlayerGui"):WaitForChild("SideFrames"):WaitForChild("Bees")
	local list = frame:WaitForChild("List")
	self.Frame = frame
	self.List = list
	self.RowTemplate = list:WaitForChild("Animal1"):Clone()
	local unequip, equip = list.Animal1.Equip, list:WaitForChild("Animal4").Equip
	self.ButtonLooks = {
		Unequip = { Gradient = unequip.Gradient.Color, Depth = unequip.Depth3D.BackgroundColor3 },
		Equip = { Gradient = equip.Gradient.Color, Depth = equip.Depth3D.BackgroundColor3 },
	}
	for _, sample in list:GetChildren() do
		if sample:IsA("GuiObject") and sample.Name:match("^Animal%d") then
			sample:Destroy()
		end
	end

	for button, action in { [frame.EquipBest] = "EquipBestBees", [frame.Header.BuyEquipSlot] = "UpgradePlot" } do
		button:SetAttribute("Type", "Action")
		button:SetAttribute("Action", action)
		button:AddTag("GuiButton")
		self.ButtonsController:Link(button)
	end
end

function BeeController:makePreview(row: Frame, beeId: string)
	local viewport = row.AnimalPreview
	viewport.WorldModel:ClearAllChildren()
	local template = beeAssets:FindFirstChild(beesConfig.Bees[beeId].Model)
	if not template then
		return
	end
	local model = template:Clone()
	model:PivotTo(CFrame.new())
	model.Parent = viewport.WorldModel
	local boxCFrame, boxSize = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	-- Three quarters from the front, a little above.
	local direction = (Vector3.new(0.6, 0.35, -1)).Unit
	camera.CFrame = CFrame.lookAt(boxCFrame.Position + direction * boxSize.Magnitude * 1.35, boxCFrame.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

function BeeController:makeRow(uid: string, beeId: string): Frame
	local bee = beesConfig.Bees[beeId]
	local row = self.RowTemplate:Clone()
	row.Name = uid
	row.AnimalName.Text = bee.Name
	row.AnimalName.TextColor3 = rarityColors[bee.Rarity] or rarityColors.Common
	row.Burst:AddTag("SpinningRays")
	local button = row.Equip
	button:SetAttribute("Type", "Action")
	button:SetAttribute("Action", "ToggleBee")
	button:SetAttribute("BeeUid", uid)
	button:AddTag("GuiButton")
	self:makePreview(row, beeId)
	row.Parent = self.List
	self.ButtonsController:Link(button)
	return row
end

function BeeController:refreshFrame()
	local bees = self.DataController:GetValue("Bees") or {}

	-- Only the bees out on your plot: one you take off is back in your hotbar, so its card goes.
	for uid, row in self.Rows do
		if not bees[uid] or not bees[uid].Active then
			self.ButtonsController:Destroy(row.Equip)
			row:Destroy()
			self.Rows[uid] = nil
		end
	end

	local order, active = {}, 0
	for uid, bee in bees do
		local config = beesConfig.Bees[bee.Bee]
		if not config or not bee.Active then
			continue
		end
		local row = self.Rows[uid] or self:makeRow(uid, bee.Bee)
		self.Rows[uid] = row
		local income = beesConfig.Income(bee.Bee, bee.Weight)
		row.Income.Text = `${NumberShortner(income)}/s`
		local weightLabel = row:FindFirstChild("Weight")
		if weightLabel then
			weightLabel.Text = beesConfig.WeightText(bee.Bee, bee.Weight)
		end
		local look = if bee.Active then self.ButtonLooks.Unequip else self.ButtonLooks.Equip
		row.Equip.Label.Text = if bee.Active then "Unequip" else "Equip"
		colorButton(row.Equip, look.Gradient, look.Depth)
		row.Burst.Visible = bee.Active
		row:SetAttribute("Equipped", bee.Active)
		if bee.Active then
			active += 1
		end
		table.insert(order, { Uid = uid, Active = bee.Active, Income = income })
	end

	-- Active first, then the best earners.
	table.sort(order, function(a, b)
		if a.Active ~= b.Active then
			return a.Active
		end
		return a.Income > b.Income
	end)
	for index, entry in order do
		self.Rows[entry.Uid].LayoutOrder = index
	end

	local plot = self.PlotController:GetPlot()
	local level = plot and plot:GetAttribute("PlotLevel") or 1
	local maxBees = plotUpgradeConfig.GetLevel(level).MaxBees
	self.Frame.Header.Title.Text = `{active}/{maxBees} Active`
	local nextLevel = plotUpgradeConfig.Levels[level + 1]
	self.Frame.Header.BuyEquipSlot.Label.Text = if nextLevel
		then `+{nextLevel.MaxBees - maxBees} EQUIP [${NumberShortner(nextLevel.Cost)}]`
		else "MAX SLOTS"
end

-- Cash button -----------------------------------------------------------------------------------------------

function BeeController:playCollect(touchPart: BasePart)
	if not touchPart or not touchPart.Parent then
		return
	end
	-- Snaps to a darker shade of its colour, then straight back.
	self.ButtonColors[touchPart] = self.ButtonColors[touchPart] or touchPart.Color
	local color = self.ButtonColors[touchPart]
	touchPart.Color = color:Lerp(Color3.new(0, 0, 0), collectEffect.Darken)
	local flash = {}
	self.ButtonFlashes[touchPart] = flash
	task.delay(collectEffect.Time, function()
		if self.ButtonFlashes[touchPart] == flash and touchPart.Parent then
			touchPart.Color = color
		end
	end)
end

-- Where the mouse points on your plot, at bee flying height (nil off your plot: the bee goes anywhere on it).
function BeeController:pointerSpot(): Vector3?
	local plot = self.PlotController:GetPlot()
	local area = plot and PlotArea.Get(plot)
	if not area then
		return nil
	end
	local mouse = UserInputService:GetMouseLocation()
	local ray = workspace.CurrentCamera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	local spot = hit and Vector3.new(hit.Position.X, area.Center.Y + flyConfig.HoverHeight, hit.Position.Z)
	return if spot and PlotArea.Contains(area, spot, flyConfig.EdgeMargin) then spot else nil
end

-- While you hold a bee: a see-through copy of it (its size) hovers where it'll go, following your pointer
-- on your plot (hidden off it), facing you. Gone when you put it away.
function BeeController:showPreview(tool: Tool)
	self:hidePreview()
	local beeId = tool:GetAttribute("BeeId")
	local config = beeId and beesConfig.Bees[beeId]
	local template = config and beeAssets:FindFirstChild(config.Model)
	if not template then
		return
	end
	local ghost = template:Clone()
	ghost.Name = "BeePlacementPreview"
	ghost:ScaleTo(ghost:GetScale() * flyConfig.Scale * beesConfig.ShownScale(tool:GetAttribute("Weight") :: number?))
	for _, part in ghost:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.CastShadow = false
			part.LocalTransparencyModifier = beesConfig.PlacementPreview.Transparency
		end
	end
	self.Preview = { Tool = tool, Model = ghost }
	-- As high as it'll fly: big ones higher, so all of it clears the floor (like BeeService puts it out).
	local lift = beesConfig.FlyHeight(ghost) - flyConfig.HoverHeight
	self.PreviewConnection = RunService.RenderStepped:Connect(function()
		local spot = self:pointerSpot()
		if not spot then
			ghost.Parent = nil
			return
		end
		spot += Vector3.new(0, lift, 0)
		local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
		ghost:PivotTo(if look.Magnitude > 0.01 then CFrame.lookAt(spot, spot - look) else CFrame.new(spot))
		ghost.Parent = workspace
	end)
end

function BeeController:hidePreview()
	if self.PreviewConnection then
		self.PreviewConnection:Disconnect()
		self.PreviewConnection = nil
	end
	if self.Preview then
		self.Preview.Model:Destroy()
		self.Preview = nil
	end
end

-- Clicking while holding a bee (a tool in the hotbar) puts it out on your plot, where you're pointing.
function BeeController:watchCharacter(character: Model)
	local function bind(tool: Instance)
		if not tool:IsA("Tool") or not tool:GetAttribute("BeeUid") then
			return
		end
		self:showPreview(tool) -- it's in your hand
		if not tool:GetAttribute("Bound") then
			tool:SetAttribute("Bound", true)
			tool.Activated:Connect(function()
				self:SetActive(tool:GetAttribute("BeeUid"), true, self:pointerSpot())
			end)
		end
	end
	for _, tool in character:GetChildren() do
		bind(tool)
	end
	character.ChildAdded:Connect(bind)
	character.ChildRemoved:Connect(function(tool)
		if self.Preview and self.Preview.Tool == tool then
			self:hidePreview()
		end
	end)
end

-- LifeCycle
function BeeController:KnitInit()
	self.BeeService = knit.GetService("BeeService")
	self.DataController = knit.GetController("DataController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
	self.PlotController = knit.GetController("PlotController")
end

function BeeController:KnitStart()
	for _, bee in CollectionService:GetTagged("PlotBee") do
		self:addBee(bee)
	end
	CollectionService:GetInstanceAddedSignal("PlotBee"):Connect(function(bee)
		self:addBee(bee)
	end)
	RunService.RenderStepped:Connect(function(deltaTime: number)
		self:step(deltaTime)
	end)
	self.BeeService.BeesEarned:Connect(function(earned)
		self:onEarned(earned)
	end)
	self.BeeService.Collected:Connect(function(touchPart)
		self:playCollect(touchPart)
	end)
	player.CharacterAdded:Connect(function(character)
		self:watchCharacter(character)
	end)
	if player.Character then
		self:watchCharacter(player.Character)
	end

	task.spawn(function()
		player:WaitForChild("ClientReady")
		self:setupFrame()
		self:refreshFrame()
		self.DataController:GetValueChangedSignal("Bees"):Connect(function()
			self:refreshFrame()
		end)
		local plot = self.PlotController:GetPlot()
		if plot then
			plot:GetAttributeChangedSignal("PlotLevel"):Connect(function()
				self:refreshFrame()
			end)
		end
	end)
end

return BeeController
