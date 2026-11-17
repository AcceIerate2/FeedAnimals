-- Roblox Services
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local Spring = require(ReplicatedStorage.src.utility.Spring)

-- Config
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)

-- Essentials
local player = Players.LocalPlayer
local watering = treesConfig.Watering

-- Helper Functions
-- A joint the pose can drive: classic Motor6Ds and the newer AnimationConstraints both take a Transform.
local function jointOf(character: Model, partName: string, jointName: string): Instance?
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint
	end
	return nil
end

-- The arm and can at phase (0-1) of the way through a sweep: watering.Poses, eased between.
local function poseAt(phase: number): (number, number, number, number)
	local poses = watering.Poses
	for i = 1, #poses - 1 do
		local from, to = poses[i], poses[i + 1]
		if phase <= to.At then
			local u = if to.At > from.At then (phase - from.At) / (to.At - from.At) else 1
			u = u * u * (3 - 2 * u)
			return from.Shoulder + (to.Shoulder - from.Shoulder) * u,
				from.Elbow + (to.Elbow - from.Elbow) * u,
				from.Tilt + (to.Tilt - from.Tilt) * u,
				(from.Sweep or 0) + ((to.Sweep or 0) - (from.Sweep or 0)) * u
		end
	end
	local last = poses[#poses]
	return last.Shoulder, last.Elbow, last.Tilt, last.Sweep or 0
end

-- A sound under SoundService.src.Sfx by its path ("Watering/Boost").
local function sfx(path: string?): Sound?
	local node = SoundService:FindFirstChild("src")
	node = node and node:FindFirstChild("Sfx")
	for name in (path or ""):gmatch("[^/]+") do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("Sound") then node else nil
end

-- A small splash at the spout, using the same droplets as normal watering.
local function splash(entry)
	local water = entry.Water
	if not water or not water:IsA("ParticleEmitter") then
		return
	end
	local effect = water:Clone()
	effect.Name = "BoostSplash"
	effect.Enabled = false
	effect.Rate = 0
	effect.Color = treesConfig.Boost.WaterColor
	effect.Lifetime = NumberRange.new(0.25, 0.45)
	effect.Speed = NumberRange.new(4, 7)
	effect.SpreadAngle = Vector2.new(35, 35)
	effect.Parent = water.Parent
	effect:Emit(treesConfig.Boost.SplashCount)
	Debris:AddItem(effect, 0.6)
end

local function scaledSize(size: UDim2, factor: number): UDim2
	return UDim2.new(size.X.Scale * factor, size.X.Offset * factor, size.Y.Scale * factor, size.Y.Offset * factor)
end

-- A copy of the watering can: anchored and moved by hand each frame (so it never pulls on the character).
local function makeCan(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild(watering.Model)
	if not template or not template:IsA("Model") then
		return nil
	end
	local can = template:Clone()
	for _, part in can:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end
	can.Parent = workspace
	return can
end

-->
-- Watering the tree (TreeService). On every screen, while someone sits on their own tree's chair (their Watering
-- attribute), their right arm holds a watering can out over the tree, pouring the whole time and sweeping slowly
-- from side to side, with its pour sound looping (treesConfig.Watering). While their x2 is on (their
-- WateringBoostUntil attribute) the can gives a small splash and pours brighter blue water. The pose goes on top of their sitting animation each frame (the joints' Transform,
-- after the Animator, like FeedingController). For you, the STOP button (StarterGui.Watering.Stop, copied from the
-- treadmill's) shows while you water: it stands you up beside the chair. Every so often an x2 button pops up too
-- (StarterGui.Watering.BoostTemplate, also the treadmill's; treesConfig.Boost): click it for double Fruits a while.
local WateringController = knit.CreateController({
	Name = "WateringController",
	Waterers = {}, -- [player]: { Character, Hand, Root, Can, Water, Pour, Started, Tilt, Sweep, Boosted }
	Stopping = false,
	BoostButtons = {}, -- [token]: its frame
})

-- Public Methods
-- An x2 button (its Token attribute says which).
function WateringController:ClaimBoost(button: GuiButton)
	local token = button:GetAttribute("Token")
	if not token or not self.BoostButtons[token] or button:GetAttribute("Claiming") then
		return
	end
	button:SetAttribute("Claiming", true)
	-- Only celebrate accepted boosts; a failed request leaves the circle available to retry.
	self.TreeService:ClaimBoost(token):andThen(function(accepted: boolean)
		task.spawn(self.removeBoost, self, token, accepted == true)
		if not accepted then
			return
		end
		local sound = sfx(treesConfig.Boost.Sound)
		if sound then
			local click = sound:Clone()
			click.Volume = treesConfig.Boost.SoundVolume
			click.Parent = SoundService
			click:Play()
			Debris:AddItem(click, 10)
		end
	end):catch(function(err)
		if button.Parent then
			button:SetAttribute("Claiming", nil)
		end
		warn(err)
	end)
end

-- The STOP button.
function WateringController:Stop()
	if self.Stopping or not player:GetAttribute("Watering") then
		return
	end
	self.Stopping = true
	self.TreeService
		:StopWatering()
		:andThen(function()
			self:stepAside()
		end)
		:catch(warn)
		:finally(function()
			self.Stopping = false
		end)
end

-- Private Methods
-- Off the chair, onto the ground beside it (Chair.LeaveOffset), facing the tree, so you don't sit straight back down.
function WateringController:stepAside()
	local plot = self.PlotController:GetPlot()
	local chair = plot and plot:FindFirstChild("TreeChair")
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not chair or not humanoid or not root then
		return
	end
	humanoid.Sit = false
	local box, size = chair:GetBoundingBox()
	local pivot = chair:GetPivot()
	local spot = pivot:PointToWorldSpace(treesConfig.Chair.LeaveOffset)
	local ground = box.Position.Y - size.Y / 2
	local height = humanoid.HipHeight + root.Size.Y / 2
	local at = Vector3.new(spot.X, ground + height + 0.1, spot.Z)
	character:PivotTo(CFrame.new(at) * pivot.Rotation)
end

function WateringController:start(waterer: Player)
	local character = waterer.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not hand or not root then
		return
	end
	local can = makeCan()
	local water = can and can:FindFirstChild("Water", true)
	local entry = {
		Character = character,
		Hand = hand,
		Root = root,
		Can = can,
		Water = water,
		WaterColor = water and water.Color,
		WaterRate = water and water.Rate,
		Started = os.clock(),
		Tilt = 0,
		Sweep = 0,
		Boosted = false,
	}
	-- The pour, looping from the spout (heard by everyone near).
	local pour = sfx(watering.PourSound)
	if pour and water then
		entry.Pour = pour:Clone()
		entry.Pour.Parent = water.Parent
		entry.Pour:Play()
	end
	self.Waterers[waterer] = entry
end

function WateringController:stop(waterer: Player)
	local entry = self.Waterers[waterer]
	if entry then
		self.Waterers[waterer] = nil
		self:setBoosted(entry, false)
		if entry.Can then
			entry.Can:Destroy() -- its pour sound with it
		end
	end
end

-- Boost feedback is local to the can, and only starts after server acceptance.
function WateringController:setBoosted(entry, on: boolean, _waterer: Player?)
	if entry.Boosted == on then
		return
	end
	entry.Boosted = on
	if entry.Water then
		entry.Water.Color = if on then treesConfig.Boost.WaterColor else entry.WaterColor
		entry.Water.Rate = if on then entry.WaterRate * treesConfig.Boost.WaterRate else entry.WaterRate
	end
	if on then
		splash(entry)
	end
end

-- Their arm where it is in the pour (eased in over BlendTime when they sit down).
function WateringController:pose(entry, now: number)
	local elapsed = now - entry.Started
	local phase = (elapsed / watering.Cycle) % 1
	local weight = math.clamp(elapsed / watering.BlendTime, 0, 1)
	weight = weight * weight * (3 - 2 * weight)
	local shoulderDeg, elbowDeg, tiltDeg, sweepDeg = poseAt(phase)
	entry.Tilt = tiltDeg * weight
	entry.Sweep = sweepDeg * weight

	local character = entry.Character
	local shoulder = jointOf(character, "RightUpperArm", "RightShoulder")
	if shoulder then
		-- Turned (sweep) then lifted forward, so the raised arm swings across in front of them.
		local arm = CFrame.Angles(0, math.rad(sweepDeg), 0) * CFrame.Angles(math.rad(shoulderDeg), 0, 0)
		shoulder.Transform = shoulder.Transform:Lerp(arm, weight)
		local elbow = jointOf(character, "RightLowerArm", "RightElbow")
		if elbow then
			elbow.Transform = elbow.Transform:Lerp(CFrame.Angles(math.rad(elbowDeg), 0, 0), weight)
		end
		return
	end
	-- R6: one stiff arm from a joint in the Torso turned on its side, so it lifts forward round its Z.
	local r6 = jointOf(character, "Torso", "Right Shoulder")
	if r6 then
		r6.Transform = r6.Transform:Lerp(CFrame.Angles(0, 0, math.rad(shoulderDeg + elbowDeg / 2)), weight)
	end
end

-- The can in their hand (after the pose has moved it), facing the way they do turned by the sweep, tipped by the pour.
function WateringController:placeCan(entry)
	local can = entry.Can
	if not can then
		return
	end
	local hand = entry.Hand
	local at = hand.CFrame:PointToWorldSpace(watering.Grip)
	local turn = CFrame.Angles(0, math.rad(entry.Sweep), 0) * CFrame.Angles(math.rad(entry.Tilt), 0, 0)
	can:PivotTo(CFrame.new(at) * entry.Root.CFrame.Rotation * turn)
	if entry.Water then
		entry.Water.Enabled = entry.Tilt <= watering.PourTilt
	end
end

function WateringController:update()
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	for _, waterer in Players:GetPlayers() do
		local entry = self.Waterers[waterer]
		local wants = waterer:GetAttribute("Watering") == true and waterer.Character ~= nil
		if entry and (not wants or entry.Character ~= waterer.Character) then
			self:stop(waterer)
			entry = nil
		end
		if wants and not entry then
			self:start(waterer)
			entry = self.Waterers[waterer]
		end
		if entry then
			local boostedUntil = waterer:GetAttribute("WateringBoostUntil")
			self:setBoosted(entry, typeof(boostedUntil) == "number" and boostedUntil > serverNow, waterer)
			-- One character going wrong mustn't stop the others.
			local ok, err = pcall(self.pose, self, entry, now)
			if not ok and not self.Warned then
				self.Warned = true
				warn(`[WateringController] {waterer.Name}: {err}`)
			end
		end
	end
	for waterer in self.Waterers do
		if waterer.Parent ~= Players then
			self:stop(waterer)
		end
	end
end

-- Your own tree's "Berry Bush / +3 Fruits / s" label (TreeService's FruitLabel): hidden while you sit watering it,
-- since the camera's right up against it then (it'd cover half a phone screen).
function WateringController:showTreeLabel(shown: boolean)
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			for _, item in plot:GetDescendants() do
				if item:IsA("BillboardGui") and item.Name == "FruitLabel" then
					item.Enabled = shown
				end
			end
		end
	end
end

function WateringController:setupButton()
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("Watering", 30)
	local button = gui and gui:WaitForChild("Stop", 10)
	if not button then
		warn("[WateringController] StarterGui.Watering.Stop is missing")
		return
	end
	self.Button = button
	self.ButtonGui = gui
	self.ButtonHome = button.Position -- where it's put in Studio
	-- Never too small to tap on a phone.
	local minSize = button:FindFirstChild("MinSize") or Instance.new("UISizeConstraint")
	minSize.Name = "MinSize"
	minSize.MinSize = watering.ButtonMinSize
	minSize.Parent = button
	local status = Instance.new("TextLabel")
	status.Name = "BoostStatus"
	status.BackgroundTransparency = 1
	status.AnchorPoint = Vector2.new(0.5, 1) -- centred over the STOP button
	local look = treesConfig.Boost.Status
	status.Size = UDim2.fromScale(look.Width, look.Height) -- shares of the screen: the same size on any device
	status.FontFace = button.Label.FontFace
	status.Text = `x{treesConfig.Boost.Multiplier} FRUIT`
	status.TextScaled = true
	status.TextColor3 = treesConfig.Boost.Popup.Color
	status.Visible = false
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = look.MaxTextSize
	textLimit.Parent = status
	local outline = Instance.new("UIStroke")
	outline.Name = "Outline"
	outline.Thickness = look.Outline
	outline.Parent = status
	local scale = Instance.new("UIScale")
	scale.Parent = status
	local track = Instance.new("Frame")
	track.Name = "TimeLeft"
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.new(0.5, 0, 1, look.BarGap)
	track.Size = UDim2.fromScale(look.BarWidth, look.BarHeight)
	track.BorderSizePixel = 0
	track.BackgroundColor3 = Color3.fromRGB(85, 42, 12)
	track.Parent = status
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Color3.fromRGB(255, 155, 35)
	fill.Parent = track
	status.Parent = gui
	self.BoostStatus = status
	local function refresh()
		local isWatering = player:GetAttribute("Watering") == true
		button.Visible = isWatering
		self:showTreeLabel(not isWatering)
		if not isWatering then
			status.Visible = false
			self.BoostStatusActive = false
			if self.BoostStatusTween then
				self.BoostStatusTween:Cancel()
			end
			Spring.stop(scale)
			for token in self.BoostButtons do
				task.spawn(self.removeBoost, self, token, false)
			end
		end
	end
	refresh()
	player:GetAttributeChangedSignal("Watering"):Connect(refresh)
end

-- The original circular x2 button: pop in, then wobble until clicked.
function WateringController:showBoost(token: string)
	local gui = self.ButtonGui
	local template = gui and gui:FindFirstChild("BoostTemplate")
	if not template or self.BoostButtons[token] or not player:GetAttribute("Watering") then
		return
	end
	local settings = treesConfig.Boost
	local frame = template:Clone()
	frame.Name = "Boost"
	frame.Position = UDim2.fromScale(
		math.random() * (settings.Area.X.Max - settings.Area.X.Min) + settings.Area.X.Min,
		math.random() * (settings.Area.Y.Max - settings.Area.Y.Min) + settings.Area.Y.Min
	)
	local button = frame.Button
	button.Label.Text = `x{settings.Multiplier}`
	button:SetAttribute("Token", token)
	button:SetAttribute("Type", "Action")
	button:SetAttribute("Action", "ClaimWateringBoost")
	local size = frame.Size
	frame.Size = UDim2.fromScale(0, 0)
	frame.Rotation = -6
	frame.Visible = true
	frame.Parent = gui
	self.BoostButtons[token] = frame
	self.ButtonsController:Link(button)
	Spring.target(frame, 0.55, 4, { Size = size })
	TweenService:Create(frame, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Rotation = 6,
	}):Play()
end

-- Clicked: it squashes for a beat, then bursts (grows and fades). Not clicked (you got up): it shrinks away.
function WateringController:removeBoost(token: string, claimed: boolean)
	local frame = self.BoostButtons[token]
	if not frame then
		return
	end
	self.BoostButtons[token] = nil
	self.ButtonsController:Unlink(frame.Button)
	frame.Button.Active = false
	Spring.stop(frame)

	local size = frame.Size
	local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local grow = if claimed then 1.6 else 0
	if claimed then
		local squash = treesConfig.Boost.Squash
		local press = TweenService:Create(frame, TweenInfo.new(0.06, Enum.EasingStyle.Quad), {
			Size = scaledSize(size, squash),
		})
		press:Play()
		press.Completed:Wait()
		for _, child in frame:GetDescendants() do
			if child:IsA("GuiObject") then
				TweenService:Create(child, info, { BackgroundTransparency = 1 }):Play()
			end
			if child:IsA("ImageButton") or child:IsA("ImageLabel") then
				TweenService:Create(child, info, { ImageTransparency = 1 }):Play()
			elseif child:IsA("TextLabel") then
				TweenService:Create(child, info, { TextTransparency = 1 }):Play()
			elseif child:IsA("UIStroke") then
				TweenService:Create(child, info, { Transparency = 1 }):Play()
			end
		end
	end
	local tween = TweenService:Create(frame, info, { Size = scaledSize(size, grow) })
	tween.Completed:Connect(function()
		frame:Destroy()
	end)
	tween:Play()
end

-- The top of the toolbar (and the backpack above it, while that's open) in pixels from the top of the screen, or
-- nil if there's none showing.
function WateringController:toolbarTop(): number?
	local backpackGui = player.PlayerGui:FindFirstChild("BackpackGui")
	local backpack = backpackGui and backpackGui:FindFirstChild("Backpack")
	if not backpack or not backpackGui.Enabled then
		return nil
	end
	local top
	for _, name in { "Hotbar", "Inventory" } do
		local frame = backpack:FindFirstChild(name)
		if frame and frame:IsA("GuiObject") and frame.Visible and frame.AbsoluteSize.Y > 0 then
			-- Only its slots that are showing count (the Hotbar frame is as wide as the screen).
			for _, slot in frame:GetDescendants() do
				if slot:IsA("GuiObject") and slot.Visible and slot.Parent == frame and slot.AbsoluteSize.Y > 0 then
					top = math.min(top or math.huge, slot.AbsolutePosition.Y)
				end
			end
		end
	end
	-- AbsolutePosition is in one space for every gui (whatever its inset), so this is ready to compare.
	return top
end

-- Keeps the STOP button centred across the screen, just over the toolbar, every frame it's shown, with the x2
-- status centred over it.
function WateringController:placeButton()
	local button, gui = self.Button, self.ButtonGui
	if not button or not button.Visible then
		return
	end
	-- Centred across the screen, low down: just over the toolbar (or the backpack), never up in the middle.
	-- (Positions are offsets inside its gui, so the toolbar's top is taken from where the gui starts.)
	local screen = gui.AbsoluteSize
	local centre = screen.X / 2
	local bottom = screen.Y - watering.ButtonMargin
	local top = self:toolbarTop()
	if top then
		bottom = top - gui.AbsolutePosition.Y - watering.ButtonGap
	end
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.fromOffset(math.floor(centre), math.floor(bottom))
	local untilTime = player:GetAttribute("WateringBoostUntil")
	local status = self.BoostStatus
	if status then
		local left = if typeof(untilTime) == "number" then math.max(untilTime - workspace:GetServerTimeNow(), 0) else 0
		local active = left > 0
		if active ~= self.BoostStatusActive then
			self.BoostStatusActive = active
			if self.BoostStatusTween then
				self.BoostStatusTween:Cancel()
			end
			if active then
				status.Visible = true
				status.TextTransparency = 1
				status.UIScale.Scale = 0.94
				Spring.target(status.UIScale, 0.9, 5, { Scale = 1 })
			end
			local fade = TweenService:Create(status, TweenInfo.new(0.15), { TextTransparency = if active then 0 else 1 })
			self.BoostStatusTween = fade
			fade.Completed:Once(function()
				if not self.BoostStatusActive then
					status.Visible = false
				end
			end)
			fade:Play()
		end
		status.Outline.Transparency = status.TextTransparency
		status.TimeLeft.BackgroundTransparency = status.TextTransparency
		status.TimeLeft.Fill.BackgroundTransparency = status.TextTransparency
		status.TimeLeft.Fill.Size = UDim2.fromScale(math.clamp(left / treesConfig.Boost.Duration, 0, 1), 1)
		-- Just over the button, with room under it for the time-left bar.
		local look = treesConfig.Boost.Status
		local clearance = look.BarGap + status.TimeLeft.AbsoluteSize.Y + 6
		status.Position = UDim2.fromOffset(math.floor(centre), math.floor(bottom - button.AbsoluteSize.Y - clearance))
	end
end

-- LifeCycle
function WateringController:KnitInit()
	self.TreeService = knit.GetService("TreeService")
	self.PlotController = knit.GetController("PlotController")
	self.ButtonsController = knit.GetController("ButtonsController")
end

function WateringController:KnitStart()
	-- After the characters' own animations, before physics, so the pose is on top of them this frame; the can
	-- follows the posed hand once physics has moved it.
	RunService.PreSimulation:Connect(function()
		self:update()
	end)
	RunService.PostSimulation:Connect(function()
		for _, entry in self.Waterers do
			self:placeCan(entry)
		end
	end)
	RunService.RenderStepped:Connect(function()
		self:placeButton()
	end)
	task.spawn(function()
		self:setupButton()
		self.TreeService.ShowBoost:Connect(function(token: string)
			self:showBoost(token)
		end)
	end)
end

return WateringController
