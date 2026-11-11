-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local Spring = require(ReplicatedStorage.src.utility.Spring)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)
local animalAnimationsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalAnimationsConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer
local font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
local readyColor = Color3.fromRGB(105, 255, 38)
local robuxGlyph = utf8.char(0xE002)

-- Helper Functions
local function secondsLeft(readyAt: number): number
	return math.max(math.ceil(readyAt - workspace:GetServerTimeNow()), 0)
end

-- 45s, 3m 05s, 1h 02m
local function formatTime(seconds: number): string
	if seconds >= 3600 then
		return string.format("%dh %02dm", seconds // 3600, seconds % 3600 // 60)
	elseif seconds >= 60 then
		return string.format("%dm %02ds", seconds // 60, seconds % 60)
	end
	return `{seconds}s`
end

local function makeText(name: string, parent: Instance, position: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Position = position
	label.Size = size
	local outline = Instance.new("UIStroke")
	outline.Thickness = 2
	outline.Parent = label
	label.Parent = parent
	return label
end

local function colorHex(color: Color3): string
	return string.format("#%02X%02X%02X", color.R * 255, color.G * 255, color.B * 255)
end

-->
-- Eggs growing on plots: their name and time left over them, the shake when they hatch, the animal reveal,
-- and the Eggs side frame (each growing egg with its progress, Open once it's ready, and Grow All).
local EggController = knit.CreateController({
	Name = "EggController",
	WorldEggs = {}, -- [egg part]: its time left label
	Growing = {}, -- [egg part]: { Placed (its size), Bottom, Gui, NextStep } while it grows over its countdown
	Rows = {}, -- [uid]: its row in the Eggs frame
})

-- Public Methods
function EggController:Hatch(uid: string)
	self.EggService:Hatch(uid):andThen(function(response)
		if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
			self.NotificationController:Push(response.NotificationData)
		end
	end):catch(warn)
end

function EggController:GrowAll()
	local productId = eggsConfig.GrowAllProductId
	if not productId or productId == 0 then
		self.NotificationController:Push({
			Message = "Grow All is coming soon!",
			Color = Color3.new(1, 1, 1),
			Sound = SoundService.src.Sfx.NotificationSounds.Generic,
		})
		return
	end
	self.MonetizationController:promptPurchase("Product", productId)
end

-- Private Methods
function EggController:setupWorldEgg(egg: Instance)
	if not egg:IsA("BasePart") then
		return
	end
	-- Only the owner can hatch it.
	if egg:GetAttribute("OwnerUserId") ~= player.UserId then
		local prompt = egg:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt:Destroy()
		end
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "EggInfo"
	gui.Adornee = egg
	gui.Size = UDim2.fromScale(7, 4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, egg.Size.Y / 2 + 2.7, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Parent = egg
	local rarity = egg:GetAttribute("Rarity") or "Common"
	local rarityLabel = makeText("Rarity", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.25))
	rarityLabel.Text = rarity
	rarityLabel.TextColor3 = rarityColors[rarity] or rarityColors.Common
	makeText("EggName", gui, UDim2.fromScale(0, 0.25), UDim2.fromScale(1, 0.3)).Text = egg:GetAttribute("EggName") :: string? or "Egg"
	-- Its weight (rolled when it was dropped), which its animal will have too.
	local eggConfig = eggsConfig.Eggs[egg:GetAttribute("EggId") or ""]
	makeText("Weight", gui, UDim2.fromScale(0, 0.55), UDim2.fromScale(1, 0.2)).Text =
		animalsConfig.WeightText(if eggConfig then eggConfig.Animal else "", egg:GetAttribute("Weight") :: number?)
	self.WorldEggs[egg] = makeText("TimeLeft", gui, UDim2.fromScale(0, 0.75), UDim2.fromScale(1, 0.25))
	-- The server places it at its size; here it grows from that (eggsConfig.Grow), its bottom on the floor.
	self.Growing[egg] = {
		Placed = egg.Size,
		Bottom = egg.Position - Vector3.new(0, egg.Size.Y / 2, 0),
		Gui = gui,
		NextStep = 0,
	}
	self:growEgg(egg)

	-- Its label goes once it starts hatching.
	local function checkHatching()
		if egg:GetAttribute("Hatching") then
			gui.Enabled = false
			self:growEgg(egg) -- stops growing: it hatches from the size it got to
			self:hatch(egg)
		end
	end
	egg:GetAttributeChangedSignal("Hatching"):Connect(checkHatching)
	checkHatching()
end

-- The pop: the egg puffs up as it vanishes, and a few pieces of shell in its colour are knocked up and out
-- (they fall, then fade).
local function pop(egg: BasePart)
	local hatch = eggsConfig.Hatch
	local cFrame, size = egg.CFrame, egg.Size
	local function between(min: number, max: number): number
		return min + math.random() * (max - min)
	end

	for _ = 1, hatch.Pieces do
		local piece = Instance.new("Part")
		piece.Name = "EggPiece"
		piece.Size = size * Vector3.new(
			between(hatch.PieceSize.Min.X, hatch.PieceSize.Max.X),
			between(hatch.PieceSize.Min.Y, hatch.PieceSize.Max.Y),
			between(hatch.PieceSize.Min.Z, hatch.PieceSize.Max.Z)
		)
		piece.Color = egg.Color
		piece.Material = egg.Material
		piece.CanQuery = false
		piece.CanTouch = false
		piece.CFrame = cFrame
			* CFrame.new(size * Vector3.new(between(-0.35, 0.35), between(-0.15, 0.35), between(-0.35, 0.35)))
			* CFrame.Angles(math.random() * math.pi * 2, math.random() * math.pi * 2, math.random() * math.pi * 2)
		local direction = Vector3.new(between(-1, 1), between(0.8, 1.4), between(-1, 1)).Unit
		piece.AssemblyLinearVelocity = direction * between(hatch.PieceSpeed.Min, hatch.PieceSpeed.Max)
		piece.AssemblyAngularVelocity = Vector3.new(between(-10, 10), between(-10, 10), between(-10, 10))
		piece.Parent = workspace
		TweenService:Create(
			piece,
			TweenInfo.new(hatch.PieceFadeTime, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, hatch.PieceLife - hatch.PieceFadeTime),
			{ Transparency = 1 }
		):Play()
		Debris:AddItem(piece, hatch.PieceLife)
	end

	-- It puffs up as it fades away (its drawn model follows its size and Fade, EggVisualController).
	local info = TweenInfo.new(hatch.PopTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(egg, info, { Size = size * hatch.PopScale }):Play()
	local fade = Instance.new("NumberValue")
	fade.Changed:Connect(function(value: number)
		egg:SetAttribute("Fade", value)
	end)
	TweenService:Create(fade, info, { Value = 1 }):Play()
	Debris:AddItem(fade, hatch.PopTime + 0.1)
end

-- Like ClimbForAnimals: Cracks shakes, each with the crack sound: a quick jiggle tipped one random way (side to
-- side or front and back) on its base, harder and with one more jiggle each time, the pauses between them getting
-- shorter. Then it pops and the animal comes out. The server removes the egg once it's done (HatchTime).
function EggController:hatch(egg: BasePart)
	local hatch = eggsConfig.Hatch
	local shake = hatch.Shake
	local sound = Instance.new("Sound")
	sound.SoundId = hatch.CrackSound
	sound.Volume = hatch.CrackVolume
	sound.Parent = egg

	task.spawn(function()
		local origin = egg.CFrame
		local base = CFrame.new(0, -egg.Size.Y / 2, 0) -- it tips on its bottom, not its middle
		for index = 1, hatch.Cracks do
			if not egg.Parent then
				return
			end
			local angle = math.rad(shake.Angle.Min + math.random() * (shake.Angle.Max - shake.Angle.Min) + (index - 1) * shake.Grow)
			angle *= if math.random() < 0.5 then -1 else 1
			local tilt = if math.random() < 0.5 then CFrame.Angles(0, 0, angle) else CFrame.Angles(angle, 0, 0)

			sound.PlaybackSpeed = 0.9 + math.random() * 0.2
			sound:Play()
			-- There and back, index times (it repeats one fewer, reversing each time).
			local jiggle = TweenService:Create(
				egg,
				TweenInfo.new(shake.JiggleTime, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, index - 1, true),
				{ CFrame = origin * base * tilt * base:Inverse() }
			)
			jiggle:Play()
			jiggle.Completed:Wait()
			egg.CFrame = origin
			task.wait(math.max(shake.Pause - index * shake.PauseShrink, 0))
		end

		if not egg.Parent then
			return
		end
		local position = egg.Position - Vector3.new(0, egg.Size.Y / 2, 0) -- its bottom, where the animal stands
		local eggId, ownerUserId = egg:GetAttribute("EggId"), egg:GetAttribute("OwnerUserId")
		local weight = egg:GetAttribute("Weight") :: number?
		pop(egg)
		task.wait(hatch.PopTime + hatch.RevealDelay)
		self:reveal(eggId, ownerUserId, position, weight)
	end)
end

-- The hatched animal rises out of where its egg was with spinning rays behind it, big, playing its idle and facing
-- its owner; then it flies to them, shrinking back and fading out (AnimalService puts its tool in their backpack as
-- it arrives). For show only, on everyone's screen. weight: its egg's, so it's as big as it'll be on the plot.
function EggController:reveal(eggId: string?, ownerUserId: number?, from: Vector3, weight: number?)
	local reveal = eggsConfig.Reveal
	local egg = eggId and eggsConfig.Eggs[eggId]
	local template = egg and animalsConfig.Template(egg.Animal, egg.Mutation)
	local owner = Players:GetPlayerByUserId(ownerUserId or 0)
	if not template then
		return
	end

	local model = template:Clone()
	local normalScale = animalsConfig.PlotScale(egg.Animal, template, weight)
	model:ScaleTo(normalScale * reveal.Scale)
	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			table.insert(parts, part)
		end
	end
	-- It starts standing where its egg stood (from: the egg's bottom), then lifts just a little.
	model:PivotTo(CFrame.new())
	local boxCFrame, boxSize = model:GetBoundingBox()
	from += Vector3.new(0, -(boxCFrame.Position.Y - boxSize.Y / 2), 0) -- its pivot's height above its feet
	local top = from + Vector3.new(0, reveal.Rise, 0)
	model:PivotTo(CFrame.new(from))
	model:SetAttribute("AnimalId", egg.Animal)
	model:AddTag(animalAnimationsConfig.Tag) -- plays its idle
	model.Parent = workspace
	local sound = Instance.new("Sound")
	sound.SoundId = reveal.Sound
	sound.Volume = reveal.SoundVolume
	sound.Parent = model.PrimaryPart
	sound:Play()

	-- The spinning rays, kept behind it (pushed away from the camera).
	local rays = reveal.Rays
	local box = template:GetExtentsSize() -- its size at a normal weight
	local raySize = rays.Size * math.max(math.max(box.X, box.Y, box.Z) / 4, 1) * animalsConfig.ShownScale(weight)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(raySize, raySize)
	gui.StudsOffset = Vector3.new(0, 0, -raySize * 0.4)
	gui.LightInfluence = 0
	gui.Adornee = model.PrimaryPart
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = rays.Image
	image.ImageTransparency = rays.Transparency
	image.Parent = gui
	gui.Parent = model

	local flyStart = reveal.RiseTime + reveal.FloatTime
	local finish = flyStart + reveal.FlyTime
	local start = os.clock()
	local flyFrom
	local connection
	connection = RunService.RenderStepped:Connect(function(deltaTime: number)
		local t = os.clock() - start
		local character = owner and owner.Character
		local target = character and character:FindFirstChild("HumanoidRootPart")
		image.Rotation = (image.Rotation + rays.Spin * deltaTime) % 360

		local position
		if t < reveal.RiseTime then
			local alpha = TweenService:GetValue(t / reveal.RiseTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			position = from:Lerp(top, alpha)
		elseif t < flyStart or not target then
			position = top + Vector3.new(0, math.sin((t - reveal.RiseTime) * 4) * reveal.Bob, 0)
		else
			-- Off to its owner, wherever they've moved to, shrinking back and fading as it goes.
			flyFrom = flyFrom or model:GetPivot().Position
			local alpha = math.clamp((t - flyStart) / reveal.FlyTime, 0, 1)
			local eased = TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			position = flyFrom:Lerp(target.Position, eased)
			model:ScaleTo(normalScale * (reveal.Scale + (1 - reveal.Scale) * eased))
			for _, part in parts do
				part.LocalTransparencyModifier = eased
			end
			image.ImageTransparency = rays.Transparency + (1 - rays.Transparency) * eased
		end

		-- Always facing its owner (level, so it doesn't tip over).
		local look = if target then (target.Position - position) * Vector3.new(1, 0, 1) else Vector3.zero
		local facing = if look.Magnitude > 0.05 then CFrame.lookAt(position, position + look) else CFrame.new(position)
		model:PivotTo(facing)

		if t >= finish or (t >= flyStart and not target) then
			connection:Disconnect()
			model:Destroy()
		end
	end)
end

-- Like ClimbForAnimals: every Grow.StepTime it springs a step bigger, toward Grow.Multiplier times the size it
-- was placed at by the end of its countdown (Grow All makes it ready, so it springs to full at once). Every
-- frame its bottom stays on the floor and its label stays over it. It stops when it starts hatching (it
-- hatches from however big it got).
function EggController:growEgg(egg: BasePart)
	local growing = self.Growing[egg]
	if not growing then
		return
	end
	if not egg.Parent or egg:GetAttribute("Hatching") then
		self.Growing[egg] = nil
		Spring.stop(egg)
		return
	end

	egg.Position = growing.Bottom + Vector3.new(0, egg.Size.Y / 2, 0)
	growing.Gui.StudsOffsetWorldSpace = Vector3.new(0, egg.Size.Y / 2 + 2.7, 0)
	local spot = egg:FindFirstChild("PromptSpot")
	if spot then
		spot.Position = eggsConfig.PromptOffset(egg.Size.Y) -- its Hatch prompt stays low as it grows
	end

	local grow = eggsConfig.Grow
	local now = os.clock()
	if now < growing.NextStep then
		return
	end
	growing.NextStep = now + grow.StepTime
	local weight = egg:GetAttribute("Weight") :: number?
	local growTime = eggsConfig.GrowTimeFor(egg:GetAttribute("EggId") :: string? or "", weight)
	local left = (egg:GetAttribute("ReadyAt") or 0) - workspace:GetServerTimeNow()
	local progress = if growTime > 0 then math.clamp(1 - left / growTime, 0, 1) else 1
	Spring.target(egg, grow.Damping, grow.Frequency, {
		Size = growing.Placed * (1 + progress * (grow.Multiplier - 1)),
	})
end

function EggController:updateWorldEggs()
	for egg, label in self.WorldEggs do
		if not egg.Parent then
			self.WorldEggs[egg] = nil
			continue
		end
		local left = secondsLeft(egg:GetAttribute("ReadyAt") or 0)
		label.Text = if egg:GetAttribute("Hatching") then "Hatching!" elseif left > 0 then formatTime(left) else "Ready!"
		label.TextColor3 = if left > 0 then Color3.new(1, 1, 1) else readyColor
	end
end

-- "You hatched a Rare Gold Bear!" in its rarity colour.
function EggController:revealAnimal(eggId: string)
	local egg = eggsConfig.Eggs[eggId]
	if not egg then
		return
	end
	local color = colorHex(rarityColors[egg.Rarity] or rarityColors.Common)
	self.NotificationController:Push({
		Message = `You hatched a <font color="{color}">{egg.Rarity} {egg.Name}</font>!`,
		Color = Color3.new(1, 1, 1),
		Sound = SoundService.src.Sfx.NotificationSounds.Accept,
	})
end

-- Eggs frame ---------------------------------------------------------------------------------------------

-- The frame's sample rows become the two templates: Egg1 (ready, with Open) and Egg2 (growing, with a bar).
function EggController:setupFrame()
	local frame = player:WaitForChild("PlayerGui"):WaitForChild("SideFrames"):WaitForChild("Eggs")
	local list = frame:WaitForChild("List")
	self.Frame = frame
	self.List = list
	self.ReadyTemplate = list:WaitForChild("Egg1"):Clone()
	self.GrowingTemplate = list:WaitForChild("Egg2"):Clone()
	for _, sample in list:GetChildren() do
		if sample:IsA("GuiObject") and sample.Name:match("^Egg%d") then
			sample:Destroy()
		end
	end

	local growAll = frame.Header.GrowAll
	growAll:SetAttribute("Type", "Action")
	growAll:SetAttribute("Action", "GrowAllEggs")
	growAll:AddTag("GuiButton")
	if eggsConfig.GrowAllProductId ~= 0 then
		task.spawn(function()
			local info = self.MonetizationController:getMonetizationItemInfo("Product", eggsConfig.GrowAllProductId)
			if info and info.PriceInRobux then
				growAll.Label.Text = `Grow All {robuxGlyph}{info.PriceInRobux}`
			end
		end)
	end
end

-- Its egg model (eggsConfig.Template), front on to the camera.
function EggController:makePreview(row: Frame, eggId: string)
	local viewport = row.EggPreview
	local template = eggsConfig.Template(eggId)
	if not template then
		return
	end
	viewport.WorldModel:ClearAllChildren()
	local egg = template:Clone()
	egg.Anchored = true
	egg.CFrame = eggsConfig.Facing(template)
	egg.Parent = viewport.WorldModel
	local _, size = viewport.WorldModel:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.15, -size.Magnitude * 1.5), Vector3.zero)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

function EggController:makeRow(uid: string, data, ready: boolean): Frame
	local row = (if ready then self.ReadyTemplate else self.GrowingTemplate):Clone()
	row.Name = uid
	row:SetAttribute("Ready", ready)
	row.Burst.Visible = ready
	if ready then
		row.Burst:AddTag("SpinningRays")
		local open = row.Open
		open:SetAttribute("Type", "Action")
		open:SetAttribute("Action", "OpenEgg")
		open:SetAttribute("EggUid", uid)
		open:AddTag("GuiButton")
	end
	self:makePreview(row, data.Egg)
	row.Parent = self.List
	if ready then
		self.ButtonsController:Link(row.Open)
	end
	return row
end

-- Rebuilt when the placed eggs change; a row swaps to the ready style when its egg finishes growing.
function EggController:refreshFrame()
	local placed = self.DataController:GetValue("PlacedEggs") or {}
	local now = workspace:GetServerTimeNow()

	for uid, row in self.Rows do
		local data = placed[uid]
		local ready = data and now >= data.PlacedAt + eggsConfig.GrowTimeFor(data.Egg, data.Weight)
		if not data or row:GetAttribute("Ready") ~= ready then
			if row:FindFirstChild("Open") then
				self.ButtonsController:Destroy(row.Open)
			end
			row:Destroy()
			self.Rows[uid] = nil
		end
	end

	local order = {}
	local count = 0
	for uid, data in placed do
		local egg = eggsConfig.Eggs[data.Egg]
		if not egg then
			continue
		end
		count += 1
		local growTime = eggsConfig.GrowTimeFor(data.Egg, data.Weight) -- bigger eggs take longer
		local readyAt = data.PlacedAt + growTime
		table.insert(order, { Uid = uid, ReadyAt = readyAt })
		local row = self.Rows[uid]
		if not row then
			row = self:makeRow(uid, data, now >= readyAt)
			self.Rows[uid] = row
		end
		if not row:GetAttribute("Ready") then
			local grown = math.clamp(1 - (readyAt - now) / growTime, 0, 1)
			row.GrowthProgress.Fill.Size = UDim2.fromScale(grown, 1)
			row.GrowthProgress.TimeRemaining.Text = formatTime(secondsLeft(readyAt))
		end
	end

	-- Ready first, then soonest to finish.
	table.sort(order, function(a, b)
		return a.ReadyAt < b.ReadyAt
	end)
	for index, entry in order do
		self.Rows[entry.Uid].LayoutOrder = index
	end
	self.Frame.Header.Title.Text = `Growing Eggs ({count}/{eggsConfig.MaxPlaced})`
end

-- LifeCycle
function EggController:KnitInit()
	self.EggService = knit.GetService("EggService")
	self.DataController = knit.GetController("DataController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
	self.MonetizationController = knit.GetController("MonetizationController")
end

function EggController:KnitStart()
	for _, egg in CollectionService:GetTagged("PlacedEgg") do
		task.spawn(self.setupWorldEgg, self, egg)
	end
	CollectionService:GetInstanceAddedSignal("PlacedEgg"):Connect(function(egg)
		self:setupWorldEgg(egg)
	end)
	self.EggService.Hatched:Connect(function(eggId: string)
		self:revealAnimal(eggId)
	end)
	-- Growing eggs grow smoothly, every frame.
	RunService.Heartbeat:Connect(function()
		for egg in self.Growing do
			self:growEgg(egg)
		end
	end)

	task.spawn(function()
		player:WaitForChild("ClientReady")
		self:setupFrame()
		self.ButtonsController:Link(self.Frame.Header.GrowAll)
		self.DataController:GetValueChangedSignal("PlacedEggs"):Connect(function()
			self:refreshFrame()
		end)
		while true do
			self:refreshFrame()
			self:updateWorldEggs()
			task.wait(0.25)
		end
	end)
end

return EggController
