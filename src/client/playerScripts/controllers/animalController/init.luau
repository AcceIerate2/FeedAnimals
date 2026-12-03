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
local GamepadAim = require(ReplicatedStorage.src.utility.gamepadAim)
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)
local mutationBadge = require(ReplicatedStorage.src.utility.mutationBadge)

-- Config
local animalEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.animalEffectsConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)
local plotUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.plotUpgradeConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local animalSelectConfig = require(ReplicatedStorage.src.GameConfiguration.General.animalSelectConfig)
local animalIcons = require(ReplicatedStorage.src.GameConfiguration.General.animalIconsConfig)

-- Essentials
local player = Players.LocalPlayer
local walkConfig = animalsConfig.Plot
local avoidConfig = walkConfig.Avoid
local flat = Vector3.new(1, 0, 1)
local random = Random.new()
local earnedPopup = animalEffectsConfig.EarnedPopup
local collectEffect = animalEffectsConfig.CollectEffect
local infoLabel = animalEffectsConfig.InfoLabel

-- Helper Functions
local function colorHex(color: Color3): string
	return string.format("#%02X%02X%02X", color.R * 255, color.G * 255, color.B * 255)
end

-- "Bear", or "<gold>Gold</gold> Bear" with its mutation in the mutation's colour (rich text).
local function richName(animalId: string, mutation: string?): string
	local animal = animalsConfig.Animals[animalId]
	local key = animalsConfig.MutationOf(mutation)
	local prefix = animalsConfig.Mutations[key]
	local name = if animal then animal.Name else animalId
	if prefix.Name == "" then
		return name
	end
	return `<font color="{colorHex(prefix.Color)}">{prefix.Name}</font> {name}`
end

-- Its name and how fed it is ("Gold Bunny 42%"), from a plot animal's attributes.
local function fedName(animal: Model): string
	local name = richName(animal:GetAttribute("AnimalId") or "", animal:GetAttribute("Mutation") :: string?)
	return `{name} {feedingConfig.FedText(animal:GetAttribute("Fullness") :: number?)}`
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

local function turnToward(state, look: Vector3, deltaTime: number): number
	local heading = math.atan2(-look.X, -look.Z)
	local turn = (heading - state.Yaw + math.pi) % (math.pi * 2) - math.pi
	state.Yaw += turn * math.min(walkConfig.TurnSpeed * deltaTime, 1)
	return turn
end

-->
-- Animals on your plot wandering around like ClimbForAnimals' (each client moves its own player's: a straight walk
-- at a steady speed to a spot with room, stand a moment playing their idle, pick another); animals on other plots stand spread out
-- evenly, playing their idle (nothing to move each frame); animal tools (clicking puts the animal out on your plot), and the Animals side
-- frame: the animals out on your plot (Unequip puts one back in your hotbar), Equip Best and more slots.
local AnimalController = knit.CreateController({
	Name = "AnimalController",
	Walking = {}, -- [animal model]: its walk state
	Mine = {}, -- this frame: the walk states of the animals on your plot
	DirtyPlots = {}, -- [plot]: its animals changed (another player's: set standing where they were placed)
	Rows = {}, -- [uid]: its row in the Animals frame
	ButtonColors = {}, -- [cash button TouchPart]: its own colour, to snap back to
	ButtonFlashes = {}, -- [cash button TouchPart]: its latest darkening (a quick second collect restarts it)
})

-- Public Methods
-- Putting an animal out says "<Name> Placed!" (its name in its rarity colour); taking one off is quiet (the
-- button's own click is enough).
function AnimalController:SetActive(uid: string, active: boolean, spot: Vector3?)
	local saved = (self.DataController:GetValue("Animals") or {})[uid]
	local animal = saved and animalsConfig.Animals[saved.Animal]
	self.AnimalService:SetActive(uid, active, spot):andThen(function(response)
		if respond(self.NotificationController, response) and active and animal then
			self.NotificationController:Push(notificationConfig.Make(
				`{notificationConfig.Rarity(animalsConfig.DisplayName(saved.Animal, saved.Mutation), animal.Rarity)} Placed!`,
				"Generic"
			))
		end
	end):catch(warn)
end

function AnimalController:Toggle(uid: string)
	local animal = (self.DataController:GetValue("Animals") or {})[uid]
	if animal then
		self:SetActive(uid, not animal.Active)
	end
end

-- Stops an animal on your plot where it is, turning to face holder (a part, like your character's root), until
-- it's let go (holder nil): then it carries on wandering. For AnimalSelectController.
function AnimalController:Hold(animal: Model, holder: BasePart?)
	local state = self.Walking[animal]
	if state then
		state.HeldBy = holder
		if holder then
			state.Target = nil
			self.AnimalAnimationController:SetMoving(animal, false)
		else
			state.PauseLeft = random:NextNumber(walkConfig.PauseTime.Min, walkConfig.PauseTime.Max)
		end
	end
end

function AnimalController:EquipBest()
	self.AnimalService:EquipBest():andThen(function(response)
		if respond(self.NotificationController, response) then
			soundHandler:play(SoundService.src.Sfx.NotificationSounds.Generic, { Parent = SoundService, PlayOver = true })
		end
	end):catch(warn)
end

-- Private Methods
-- Walking ---------------------------------------------------------------------------------------------------

function AnimalController:addAnimal(animal: Instance)
	if not animal:IsA("Model") or self.Walking[animal] then
		return
	end
	local center, half = animal:GetAttribute("AreaCenter"), animal:GetAttribute("AreaHalf")
	if typeof(center) ~= "Vector3" or typeof(half) ~= "Vector2" then
		return
	end
	local animalId = animal:GetAttribute("AnimalId") or ""
	local pivot = animal:GetPivot()
	local _, yaw = pivot:ToOrientation()
	local box = animal:GetExtentsSize() -- its real size on the plot (its rolled size included)
	local size = math.max(box.X, box.Y, box.Z)
	local plot = animal.Parent and animal.Parent.Parent
	self.Walking[animal] = {
		Model = animal,
		Plot = plot,
		Uid = tostring(animal:GetAttribute("AnimalUid") or animal.Name),
		Radius = math.max(box.X, box.Z) / 2 * avoidConfig.RadiusShare,
		Reach = PlotArea.ModelReach(box), -- so the whole animal stays inside the fences
		Area = { Center = center, Half = half },
		Position = pivot.Position,
		Height = pivot.Position.Y,
		Yaw = yaw,
		Target = nil,
		-- Bigger animals take longer strides.
		Speed = walkConfig.Speed * math.clamp(size / 4, 1, walkConfig.MaxSpeedScale),
		Swims = walkConfig.Swimmers[animalId] == true,
		Phase = random:NextNumber(0, 10),
		-- Just out of its egg or put out from the hotbar: off it goes.
		PauseLeft = if animal:GetAttribute("WalkOut") then 0 else random:NextNumber(0, walkConfig.PauseTime.Max),
	}
	if animal:GetAttribute("WalkOut") then
		self:pickTarget(self.Walking[animal])
	end
	if plot then
		self.DirtyPlots[plot] = true
	end
	self:showInfo(animal)

	-- Fed (AnimalService:SetWeight): it grows here, on this screen (the server leaves it alone).
	self:applyWeight(animal)
	animal:GetAttributeChangedSignal("Weight"):Connect(function()
		self:applyWeight(animal)
	end)
	-- How fed it is, next to its name over it.
	animal:GetAttributeChangedSignal("Fullness"):Connect(function()
		local root = animal.PrimaryPart or animal:FindFirstChildWhichIsA("BasePart", true)
		local info = root and root:FindFirstChild("InfoLabel")
		local gui = info and info:FindFirstChildOfClass("BillboardGui")
		local label = gui and gui:FindFirstChild("AnimalName")
		if label then
			label.Text = fedName(animal)
		end
	end)
end

-- Scales it to its Weight where it stands, keeping it on the floor at its new height, striding to its new size,
-- with its label showing its new $/s. Does nothing when it's already that size.
function AnimalController:applyWeight(animal: Model)
	local state = self.Walking[animal]
	local animalId = animal:GetAttribute("AnimalId") or ""
	local template = animalsConfig.Template(animalId, animal:GetAttribute("Mutation") :: string?)
	if not state or not template then
		return
	end
	local scale = animalsConfig.PlotScale(animalId, template, animal:GetAttribute("Weight") :: number?, animal:GetAttribute("BaseWeight") :: number?)
	if math.abs(animal:GetScale() - scale) <= scale * 1e-4 then
		return
	end
	animal:PivotTo(CFrame.new(state.Position.X, state.Height, state.Position.Z) * CFrame.Angles(0, state.Yaw, 0))
	animal:ScaleTo(scale)

	local center = animal:GetAttribute("AreaCenter") :: Vector3
	state.Height = center.Y + animalsConfig.GroundHeight(animalId, animal)
	state.Position = Vector3.new(state.Position.X, state.Height, state.Position.Z)
	if state.Target then
		state.Target = Vector3.new(state.Target.X, state.Height, state.Target.Z)
	end
	animal:PivotTo(CFrame.new(state.Position) * CFrame.Angles(0, state.Yaw, 0))
	local grown = animal:GetExtentsSize()
	state.Speed = walkConfig.Speed * math.clamp(math.max(grown.X, grown.Y, grown.Z) / 4, 1, walkConfig.MaxSpeedScale)
	state.Radius = math.max(grown.X, grown.Z) / 2 * avoidConfig.RadiusShare
	state.Reach = PlotArea.ModelReach(grown)
	local root = animal.PrimaryPart or animal:FindFirstChildWhichIsA("BasePart", true)
	local old = root and root:FindFirstChild("InfoLabel")
	if old then
		old:Destroy()
	end
	self:showInfo(animal)
end

-- Over it: its name (with its mutation), its rarity (in the rarity's colour) and what it earns a second.
function AnimalController:showInfo(animal: Model)
	local animalId = animal:GetAttribute("AnimalId") or ""
	local config = animalsConfig.Animals[animalId]
	local root = animal.PrimaryPart or animal:FindFirstChildWhichIsA("BasePart", true)
	if not config or not root then
		return
	end
	local mutation = animal:GetAttribute("Mutation") :: string?
	local boxCFrame, boxSize = animal:GetBoundingBox()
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
		{ Name = "AnimalName", Text = fedName(animal), Color = infoLabel.NameColor, Height = infoLabel.Lines.Name },
		{ Text = config.Rarity, Color = rarityColors[config.Rarity] or rarityColors.Common, Height = infoLabel.Lines.Rarity },
		{
			Text = animalsConfig.IncomeText(animalsConfig.Income(animalId, animal:GetAttribute("Weight") :: number?, mutation, animal:GetAttribute("BaseWeight") :: number?)),
			Color = infoLabel.IncomeColor,
			Height = infoLabel.Lines.Income,
		},
	}
	local top = 0
	for _, line in lines do
		local label = Instance.new("TextLabel")
		label.Name = line.Name or "Line"
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, top)
		label.Size = UDim2.fromScale(1, line.Height)
		label.FontFace = infoLabel.Font
		label.TextScaled = true
		label.RichText = true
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

-- A spot to walk to: of a few random ones, the one with the most room from the others (where they are, and
-- where they're heading).
function AnimalController:pickTarget(state)
	local best, bestRoom = nil, -math.huge
	for _ = 1, avoidConfig.TargetTries do
		local point = PlotArea.RandomPoint(state.Area, walkConfig.EdgeMargin + (state.Reach or 0), random)
		local room = math.huge
		for _, other in self.Mine do
			if other ~= state then
				local reach = other.Radius + state.Radius
				room = math.min(room, ((point - other.Position) * flat).Magnitude - reach)
				if other.Target then
					room = math.min(room, ((point - other.Target) * flat).Magnitude - reach)
				end
			end
		end
		if room > bestRoom then
			best, bestRoom = point, room
		end
	end
	state.Target = Vector3.new(best.X, state.Height, best.Z)
	-- Like ClimbForAnimals: one straight walk there at a steady speed, decided now (nothing changes on the way),
	-- turning to face it over the first moment.
	local look = (state.Target - state.Position) * flat
	state.From = state.Position
	state.WalkStart = os.clock()
	state.WalkTime = look.Magnitude / state.Speed
	state.FromYaw = state.Yaw
	state.ToYaw = if look.Magnitude > 0.05 then math.atan2(-look.X, -look.Z) else state.Yaw
end

-- Another player's animals: they stand where their owner put them (where the server placed them), playing their idle.
function AnimalController:layoutPlot(plot: Instance)
	for _, state in self.Walking do
		if state.Plot == plot and state.Model.Parent and not state.Parked then
			state.Target = nil
			state.Parked = true
			self.AnimalAnimationController:SetMoving(state.Model, false)
		end
	end
end

-- Its height this frame: on the floor, or for a swimmer bobbing gently over it.
local function heightAt(state, now: number): number
	if not state.Swims then
		return state.Height
	end
	return state.Height + walkConfig.SwimBob * math.sin((now + state.Phase) * math.pi * 2 / walkConfig.SwimBobTime)
end

-- Being fed (FeedingService): it follows the player feeding it around the plot, facing them.
function AnimalController:follow(animal: Model, state, root: BasePart, deltaTime: number, now: number)
	state.Following = true
	state.HeldBy = nil
	local look = (root.Position - state.Position) * Vector3.new(1, 0, 1)
	local box = animal:GetExtentsSize()
	local keep = feedingConfig.Follow.Distance + math.max(box.X, box.Z) / 2
	if look.Magnitude > keep + 0.5 then
		local goal = PlotArea.Clamp(state.Area, root.Position - look.Unit * keep, walkConfig.EdgeMargin + (state.Reach or 0))
		local toGoal = (goal - state.Position) * Vector3.new(1, 0, 1)
		local speed = state.Speed * feedingConfig.Follow.SpeedMultiplier
		if toGoal.Magnitude > 0.2 then
			state.Position += toGoal.Unit * math.min(speed * deltaTime, toGoal.Magnitude)
			self.AnimalAnimationController:SetMoving(animal, true, nil, walkConfig.WalkAnimationSpeed)
		else
			self.AnimalAnimationController:SetMoving(animal, false)
		end
	else
		self.AnimalAnimationController:SetMoving(animal, false)
	end
	-- Faces them, turning smoothly.
	if look.Magnitude > 0.1 then
		local heading = math.atan2(-look.X, -look.Z)
		local turn = (heading - state.Yaw + math.pi) % (math.pi * 2) - math.pi
		state.Yaw += turn * math.min(feedingConfig.Follow.TurnSpeed * deltaTime, 1)
	end
	local position = Vector3.new(state.Position.X, heightAt(state, now), state.Position.Z)
	animal:PivotTo(CFrame.new(position) * CFrame.Angles(0, state.Yaw, 0))
end

function AnimalController:walk(animal: Model, state, deltaTime: number, now: number)
	local function place()
		local position = Vector3.new(state.Position.X, heightAt(state, now), state.Position.Z)
		animal:PivotTo(CFrame.new(position) * CFrame.Angles(0, state.Yaw, 0))
	end

	-- Being fed: follows its feeder.
	local feeder = animal:GetAttribute("FeedingBy")
	local feederPlayer = feeder and Players:GetPlayerByUserId(feeder)
	local feederRoot = feederPlayer and feederPlayer.Character and feederPlayer.Character:FindFirstChild("HumanoidRootPart")
	if feederRoot then
		self:follow(animal, state, feederRoot, deltaTime, now)
		return
	elseif state.Following then
		-- Done eating: it stands a moment, then wanders again.
		state.Following = false
		state.Target = nil
		state.PauseLeft = walkConfig.PauseTime.Min
		self.AnimalAnimationController:SetMoving(animal, false)
		place()
	end

	-- Held (you've walked up to it): it stays where it is, turning to face you.
	if state.HeldBy then
		local look = (state.HeldBy.Position - state.Position) * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.1 then
			turnToward(state, look, deltaTime)
		end
		place()
		return
	end

	if state.PauseLeft > 0 then
		state.PauseLeft -= deltaTime
		if state.PauseLeft <= 0 then
			self:pickTarget(state)
		end
		if state.Swims then
			place()
		end
		return
	end

	if not state.Target or not state.From then
		self:pickTarget(state)
	end
	-- Straight there at a steady speed (no easing), facing it after the first TurnTime seconds.
	local elapsed = now - state.WalkStart
	local along = if state.WalkTime > 0 then math.clamp(elapsed / state.WalkTime, 0, 1) else 1
	state.Position = state.From:Lerp(state.Target, along)
	local turn = math.clamp(elapsed / walkConfig.TurnTime, 0, 1)
	state.Yaw = state.FromYaw + ((state.ToYaw - state.FromYaw + math.pi) % (math.pi * 2) - math.pi) * turn
	if along >= 1 then
		state.Target, state.From = nil, nil
		state.PauseLeft = random:NextNumber(walkConfig.PauseTime.Min, walkConfig.PauseTime.Max)
		self.AnimalAnimationController:SetMoving(animal, false)
		place()
		return
	end
	-- Its walk plays at its normal speed, like ClimbForAnimals.
	self.AnimalAnimationController:SetMoving(animal, true, nil, walkConfig.WalkAnimationSpeed)
	place()
end

function AnimalController:step(deltaTime: number)
	local myPlot = self.PlotController:GetPlot()
	local mine = self.Mine
	table.clear(mine)
	for animal, state in self.Walking do
		if not animal.Parent then
			self.Walking[animal] = nil
			if state.Plot then
				self.DirtyPlots[state.Plot] = true
			end
		elseif state.Plot == myPlot then
			if state.Parked then -- (spread out before your plot was known)
				state.Parked = false
				state.PauseLeft = random:NextNumber(0, walkConfig.PauseTime.Max)
			end
			table.insert(mine, state)
		end
	end
	-- Other plots only change when an animal comes or goes.
	for plot in self.DirtyPlots do
		self.DirtyPlots[plot] = nil
		if plot ~= myPlot then
			self:layoutPlot(plot)
		end
	end

	local camera = workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position
	local now = os.clock()
	for _, state in mine do
		if not cameraPosition or (state.Position - cameraPosition).Magnitude <= walkConfig.MaxMoveDistance then
			self:walk(state.Model, state, deltaTime, now)
		end
	end
end

-- "+$5" rising off an animal as it earns, like ClimbForAnimals' cash flow popups.
function AnimalController:showEarned(animal: Model, amount: number)
	local camera = workspace.CurrentCamera
	local boxCFrame, boxSize = animal:GetBoundingBox()
	local _, onScreen = camera:WorldToViewportPoint(boxCFrame.Position)
	local root = animal.PrimaryPart or animal:FindFirstChildWhichIsA("BasePart", true)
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

	-- Rises from the middle of the animal to just over it, fading out on the way.
	local top = root.CFrame:PointToObjectSpace(boxCFrame.Position + Vector3.new(0, boxSize.Y / 2 + popup.Rise, 0))
	TweenService:Create(attachment, TweenInfo.new(popup.RiseTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = top,
	}):Play()
	local fade = TweenInfo.new(popup.Duration, popup.FadeStyle, popup.FadeDirection)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(outline, fade, { Transparency = 1 }):Play()
	Debris:AddItem(attachment, math.max(popup.Duration, popup.RiseTime) + 0.1)
end

function AnimalController:onEarned(earned: { [string]: number })
	for animal in self.Walking do
		local amount = earned[animal:GetAttribute("AnimalUid")]
		if amount and amount > 0 then
			self:showEarned(animal, amount)
		end
	end
end

-- Animals frame ---------------------------------------------------------------------------------------------

-- Animal1 (equipped) and Animal4 (not) are the samples: one row template, and the two Equip button looks.
function AnimalController:setupFrame()
	local frame = player:WaitForChild("PlayerGui"):WaitForChild("SideFrames"):WaitForChild("Animals")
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

	for button, action in { [frame.EquipBest] = "EquipBestAnimals", [frame.Header.BuyEquipSlot] = "UpgradePlot" } do
		button:SetAttribute("Type", "Action")
		button:SetAttribute("Action", action)
		button:AddTag("GuiButton")
		self.ButtonsController:Link(button)
	end
end

-- Its card's icon (animalIconsConfig) with its mutation's badge in the corner (mutationBadge).
function AnimalController:makePreview(row: Frame, animalId: string, mutation: string?)
	row.Icon.Image = animalIcons[animalId] or ""
	mutationBadge.Set(row.Icon, mutation)
end

function AnimalController:makeRow(uid: string, saved): Frame
	local animal = animalsConfig.Animals[saved.Animal]
	local row = self.RowTemplate:Clone()
	row.Name = uid
	row.AnimalName.RichText = true
	row.AnimalName.Text = richName(saved.Animal, saved.Mutation)
	row.AnimalName.TextColor3 = rarityColors[animal.Rarity] or rarityColors.Common
	row.Burst:AddTag("SpinningRays")
	-- The box behind its picture is its rarity colour (lighter at the top), and a mutated one wears its mutation's
	-- badge in the card's top-right corner.
	local box = row:FindFirstChild("IconBox")
	local tint = box and box:FindFirstChild("Gradient")
	if tint and tint:IsA("UIGradient") then
		local look = animalSelectConfig.Card
		local color = if animal.Rarity == "Common" then look.CommonColor else rarityColors[animal.Rarity] or look.CommonColor
		tint.Rotation = 90
		tint.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), look.TopLighten), color:Lerp(Color3.new(), look.BottomDarken))
	end
	local badge = mutationBadge.Set(row, saved.Mutation)
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.fromScale(1 - 0.1 / 3, 0.1) -- inside the card's margin (0.1 of its height on every side)
	badge.Size = UDim2.fromScale(0.08, 0.24) -- square on the 3:1 card
	badge.ZIndex = 9
	local button = row.Equip
	button:SetAttribute("Type", "Action")
	button:SetAttribute("Action", "ToggleAnimal")
	button:SetAttribute("AnimalUid", uid)
	button:AddTag("GuiButton")
	-- Feed it straight from here (AnimalSelectController:FeedFromList): no hunting for it on a crowded plot.
	local feed = row:FindFirstChild("Feed")
	if feed then
		feed:SetAttribute("Type", "Action")
		feed:SetAttribute("Action", "FeedFromList")
		feed:SetAttribute("AnimalUid", uid)
		feed:AddTag("GuiButton")
	end
	self:makePreview(row, saved.Animal, saved.Mutation)
	row.Parent = self.List
	self.ButtonsController:Link(button)
	if feed then
		self.ButtonsController:Link(feed)
	end
	return row
end

function AnimalController:refreshFrame()
	local animals = self.DataController:GetValue("Animals") or {}

	-- Only the animals out on your plot: one you take off is back in your hotbar, so its card goes.
	for uid, row in self.Rows do
		if not animals[uid] or not animals[uid].Active then
			self.ButtonsController:Destroy(row.Equip)
			if row:FindFirstChild("Feed") then
				self.ButtonsController:Destroy(row.Feed)
			end
			row:Destroy()
			self.Rows[uid] = nil
		end
	end

	local order, active = {}, 0
	for uid, animal in animals do
		local config = animalsConfig.Animals[animal.Animal]
		if not config or not animal.Active then
			continue
		end
		local row = self.Rows[uid] or self:makeRow(uid, animal)
		self.Rows[uid] = row
		local income = animalsConfig.Income(animal.Animal, animal.Weight, animal.Mutation, animal.BaseWeight)
		row.Income.Text = animalsConfig.IncomeText(income)
		row.AnimalName.RichText = true
		row.AnimalName.Text = `{richName(animal.Animal, animal.Mutation)} {feedingConfig.FedText(feedingConfig.Fullness(animal))}`
		local weightLabel = row:FindFirstChild("Weight")
		if weightLabel then
			weightLabel.Text = animalsConfig.WeightText(animal.Animal, animal.Weight)
		end
		local look = if animal.Active then self.ButtonLooks.Unequip else self.ButtonLooks.Equip
		row.Equip.Label.Text = if animal.Active then "Unequip" else "Equip"
		colorButton(row.Equip, look.Gradient, look.Depth)
		row:SetAttribute("Full", feedingConfig.Fullness(animal) >= 1)
		row.Burst.Visible = animal.Active
		row:SetAttribute("Equipped", animal.Active)
		if animal.Active then
			active += 1
		end
		table.insert(order, { Uid = uid, Active = animal.Active, Income = income })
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

	self:refreshFeedButtons()

	local plot = self.PlotController:GetPlot()
	local level = plot and plot:GetAttribute("PlotLevel") or 1
	local maxAnimals = plotUpgradeConfig.GetLevel(level).MaxAnimals
	self.Frame.Header.Title.Text = `{active}/{maxAnimals} Active`
	local nextLevel = plotUpgradeConfig.Levels[level + 1]
	self.Frame.Header.BuyEquipSlot.Label.Text = if nextLevel
		then `+{nextLevel.MaxAnimals - maxAnimals} EQUIP [${NumberShortner(nextLevel.Cost)}]`
		else "MAX SLOTS"
end

-- Whether you could start feeding right now, as FeedingService checks it: you have Fruits and you're standing on
-- your plot. (A row's own animal also has to have room: its Full attribute.)
function AnimalController:canFeed(): boolean
	local fruits = self.DataController:GetValue("Fruits")
	if typeof(fruits) ~= "number" or fruits <= 0 then
		return false
	end
	local plot = self.PlotController:GetPlot()
	local area = plot and PlotArea.Get(plot)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return area ~= nil and root ~= nil and PlotArea.Contains(area, root.Position)
end

-- Each row's Feed button only shows when feeding it would work (not full, you have Fruits, you're on your plot).
-- Without it, Unequip moves into its spot (the left one), so there's never a gap.
function AnimalController:refreshFeedButtons()
	local able = self:canFeed()
	for _, row in self.Rows do
		local feed = row:FindFirstChild("Feed")
		if not feed then
			continue
		end
		local shown = able and not row:GetAttribute("Full")
		if row:GetAttribute("FeedShown") == shown then
			continue -- unchanged: leave Unequip alone (it may be mid hover bounce)
		end
		row:SetAttribute("FeedShown", shown)
		feed.Visible = shown
		local equip = row.Equip
		local home = row:GetAttribute("EquipHome")
		if typeof(home) ~= "UDim2" then
			home = equip.Position
			row:SetAttribute("EquipHome", home)
		end
		equip.Position = if shown then home else feed.Position
	end
end

-- Cash button -----------------------------------------------------------------------------------------------

function AnimalController:playCollect(touchPart: BasePart)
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

-- On a touch screen there's no pointer: the animal goes where they tap.
local function usingTouch(): boolean
	return UserInputService:GetLastInputType() == Enum.UserInputType.Touch
end

-- Where the mouse (or a tap, at that screen point) points on your plot's floor; nil off your plot.
function AnimalController:pointerSpot(tap: Vector2?): Vector3?
	local plot = self.PlotController:GetPlot()
	local area = plot and PlotArea.Get(plot)
	if not area then
		return nil
	end
	-- A controller has no pointer: just in front of them.
	if not tap and GamepadAim.Using() then
		local ahead = GamepadAim.Spot(gamepadConfig.PlaceDistance)
		local spot = ahead and Vector3.new(ahead.X, area.Center.Y, ahead.Z)
		return if spot and PlotArea.Contains(area, spot) then self:inside(area, spot) else nil
	end
	local camera = workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local ray = if tap then camera:ViewportPointToRay(tap.X, tap.Y) else camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	local spot = hit and Vector3.new(hit.Position.X, area.Center.Y, hit.Position.Z)
	return if spot and PlotArea.Contains(area, spot) then self:inside(area, spot) else nil
end

-- Anywhere on the plot works (eggs and other animals don't block it): near the fence the spot slides in, smoothly,
-- until the whole held animal (its preview's size) fits inside.
function AnimalController:inside(area, spot: Vector3): Vector3
	local preview = self.Preview
	local reach = if preview and preview.Reach then preview.Reach else 0
	return PlotArea.Clamp(area, spot, walkConfig.EdgeMargin + reach)
end

-- While you hold an animal: a see-through copy of it (its size) stands where it'll go, following your pointer
-- on your plot (hidden off it), facing you. Gone when you put it away.
function AnimalController:showPreview(tool: Tool)
	self:hidePreview()
	local animalId = tool:GetAttribute("AnimalId")
	local template = animalId and animalsConfig.Template(animalId, tool:GetAttribute("Mutation"))
	if not template then
		return
	end
	local ghost = template:Clone()
	ghost.Name = "AnimalPlacementPreview"
	ghost:ScaleTo(animalsConfig.PlotScale(animalId, template, tool:GetAttribute("Weight") :: number?, tool:GetAttribute("BaseWeight") :: number?))
	for _, part in ghost:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.CastShadow = false
			part.LocalTransparencyModifier = animalsConfig.PlacementPreview.Transparency
		end
	end
	self.Preview = { Tool = tool, Model = ghost, Reach = PlotArea.ModelReach(ghost:GetExtentsSize()) }
	-- Standing on the floor (or swimming over it) like AnimalService puts it out.
	local lift = animalsConfig.GroundHeight(animalId, ghost)
	self.PreviewConnection = RunService.RenderStepped:Connect(function()
		local spot = if usingTouch() then self.TouchSpot else self:pointerSpot()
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

function AnimalController:hidePreview()
	self.TouchSpot = nil
	if self.PreviewConnection then
		self.PreviewConnection:Disconnect()
		self.PreviewConnection = nil
	end
	if self.Preview then
		self.Preview.Model:Destroy()
		self.Preview = nil
	end
end

-- Puts the held animal out there; off your plot it says so rather than putting it somewhere random.
function AnimalController:placeHeld(tool: Tool, spot: Vector3?)
	if not spot then
		self.NotificationController:Push(notificationConfig.Make(`Place It On {notificationConfig.Highlight("Your Plot")}!`, "Decline"))
		return
	end
	self:SetActive(tool:GetAttribute("AnimalUid"), true, spot)
end

-- Clicking while holding an animal (a tool in the hotbar) puts it out on your plot, where you're pointing; on a
-- touch screen, where you tap.
function AnimalController:watchCharacter(character: Model)
	local function bind(tool: Instance)
		if not tool:IsA("Tool") or not tool:GetAttribute("AnimalUid") then
			return
		end
		self:showPreview(tool) -- it's in your hand
		if not tool:GetAttribute("Bound") then
			tool:SetAttribute("Bound", true)
			tool.Activated:Connect(function()
				if not usingTouch() then -- (a tap is handled where it landed: KnitStart)
					self:placeHeld(tool, self:pointerSpot())
				end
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
function AnimalController:KnitInit()
	self.AnimalService = knit.GetService("AnimalService")
	self.DataController = knit.GetController("DataController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
	self.PlotController = knit.GetController("PlotController")
	self.AnimalAnimationController = knit.GetController("AnimalAnimationController")
end

function AnimalController:KnitStart()
	self.AnimalService.Notify:Connect(function(notificationData)
		if TypeCheck.table(notificationData) then
			self.NotificationController:Push(notificationData)
		end
	end)
	for _, animal in CollectionService:GetTagged("PlotAnimal") do
		self:addAnimal(animal)
	end
	CollectionService:GetInstanceAddedSignal("PlotAnimal"):Connect(function(animal)
		self:addAnimal(animal)
	end)
	RunService.RenderStepped:Connect(function(deltaTime: number)
		self:step(deltaTime)
	end)
	self.AnimalService.AnimalsEarned:Connect(function(earned)
		self:onEarned(earned)
	end)
	self.AnimalService.Collected:Connect(function(touchPart)
		self:playCollect(touchPart)
	end)
	player.CharacterAdded:Connect(function(character)
		self:watchCharacter(character)
	end)
	UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processed: boolean)
		local tool = self.Preview and self.Preview.Tool
		if processed or not tool or tool.Parent ~= player.Character then
			return
		end
		-- First tap: the preview stands there. Tapping it again (within TapAgainDistance) puts it out; anywhere else
		-- on the plot just moves it.
		local spot = self:pointerSpot(position)
		local shown = self.TouchSpot
		if spot and shown and ((spot - shown) * Vector3.new(1, 0, 1)).Magnitude <= animalsConfig.PlacementPreview.TapAgainDistance then
			self.TouchSpot = nil
			self:placeHeld(tool, shown)
		elseif spot then
			self.TouchSpot = spot
		else
			self.TouchSpot = nil
			self:placeHeld(tool, nil) -- off their plot: says so
		end
	end)
	if player.Character then
		self:watchCharacter(player.Character)
	end

	task.spawn(function()
		player:WaitForChild("ClientReady")
		self:setupFrame()
		self:refreshFrame()
		self.DataController:GetValueChangedSignal("Animals"):Connect(function()
			self:refreshFrame()
		end)
		-- Feed buttons follow your Fruits, and (a few times a second while the menu is open) whether you're on your plot.
		self.DataController:GetValueChangedSignal("Fruits"):Connect(function()
			self:refreshFeedButtons()
		end)
		task.spawn(function()
			while true do
				task.wait(0.3)
				if self.Frame and self.Frame.Visible then
					self:refreshFeedButtons()
				end
			end
		end)
		local plot = self.PlotController:GetPlot()
		if plot then
			plot:GetAttributeChangedSignal("PlotLevel"):Connect(function()
				self:refreshFrame()
			end)
		end
	end)
end

return AnimalController
