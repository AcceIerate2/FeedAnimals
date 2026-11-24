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
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)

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

-- The can's design for a tree level (treesConfig.Watering.CanStyles): Body colour on its body, Trim on its rim,
-- handle and rose, plus the level's material. Returns the body parts (a Rainbow design recolours them every frame).
local function styleCan(can: Model, level: number): { BasePart }
	local styles = watering.CanStyles
	local style = styles[math.clamp(level, 1, #styles)]
	local body = {}
	for _, part in can:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local trim = watering.TrimParts[part.Name] == true
		part.Color = if trim then style.Trim else style.Body
		local material = if trim then style.TrimMaterial or style.Material else style.Material
		if material then
			part.MaterialVariant = ""
			part.Material = material
		end
		part.Reflectance = style.Reflectance or 0
		part.Transparency = if trim then 0 else style.Transparency or 0
		if not trim then
			table.insert(body, part)
		end
	end
	return if style.Rainbow then body else {}
end

-- A player's own fruit tree (TreeService puts it in their plot).
local function treeOf(waterer: Player): Model?
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		if plot:GetAttribute("OwnerUserId") == waterer.UserId then
			local tree = plot:FindFirstChild("FruitTree")
			return if tree and tree:IsA("Model") then tree else nil
		end
	end
	return nil
end

-- How far out from origin (on the trunk's middle) the tree's surface is, going level along direction: 0 if none of
-- it is at that height. (Worked out from its parts' boxes, or spheres for round ones, as decor can't be raycast.)
local function surfaceReach(tree: Model, origin: Vector3, direction: Vector3): number
	local furthest = 0
	for _, part in tree:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		-- Nowhere near that height (most of a tall tree): skipped before the dearer checks, as this runs every frame.
		if math.abs(part.Position.Y - origin.Y) > part.Size.Magnitude / 2 then
			continue
		end
		if part:FindFirstAncestor("Fruit") or part:FindFirstAncestor("Ring") then
			continue
		end
		-- Round leaves: their sphere, or the water would land in mid-air at the corners of their boxes.
		if part:IsA("Part") and part.Shape == Enum.PartType.Ball then
			local away = origin - part.Position
			local radius = math.min(part.Size.X, part.Size.Y, part.Size.Z) / 2
			local along = away:Dot(direction)
			local inside = along * along - away:Dot(away) + radius * radius
			if inside >= 0 then
				furthest = math.max(furthest, -along + math.sqrt(inside))
			end
			continue
		end
		local start = part.CFrame:PointToObjectSpace(origin)
		local way = part.CFrame:VectorToObjectSpace(direction)
		local half = part.Size / 2
		local enter, leave = -math.huge, math.huge
		for _, axis in { "X", "Y", "Z" } do
			local from, step, limit = (start :: any)[axis], (way :: any)[axis], (half :: any)[axis]
			if math.abs(step) > 1e-4 then
				local a, b = (-limit - from) / step, (limit - from) / step
				enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
			elseif math.abs(from) > limit then
				leave = -math.huge -- alongside it, never through it
			end
		end
		if leave >= enter then
			furthest = math.max(furthest, leave)
		end
	end
	return furthest
end

-- Points the stream from the spout at their tree (Watering.Aim), poured like a real can: it leaves the spout heading a
-- little down (never up; there's no pump) and falls under gravity. Where it lands follows the can: from the soil at
-- the foot of the tree up its side as the arm lifts (lift, 0-1), and round it as the arm sweeps (sweep, degrees).
-- Returns where it lands.
local function aimWater(water: ParticleEmitter, tree: Model, lift: number, sweep: number): Vector3?
	local spout = water.Parent
	if not spout or not spout:IsA("Attachment") then
		return nil
	end
	local aim = watering.Aim
	local from = spout.WorldPosition
	-- Arm down: the soil, Near studs out from the trunk on the can's side (so you see it land). Arm up: on the tree's
	-- side, TopDrop under the spout. Always on the outside of the tree, never hidden inside it.
	local base = tree:GetPivot().Position -- the bottom of its trunk
	local flat = Vector3.new(from.X - base.X, 0, from.Z - base.Z)
	local toward = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local side = CFrame.Angles(0, -math.rad(sweep * aim.SweepTurn), 0):VectorToWorldSpace(toward)
	local low = base.Y + aim.Height
	local high = math.max(from.Y - aim.TopDrop, low)
	local middle = Vector3.new(base.X, low + (high - low) * lift, base.Z)
	local out = math.max(aim.Near * (1 - lift), surfaceReach(tree, middle, side) + aim.SurfaceGap)
	local target = middle + side * math.min(out, flat.Magnitude * 0.9)
	-- Falling from the spout: starts DownSpeed downwards, gravity does the rest; the sideways speed covers the gap in
	-- exactly the time it takes to fall that far.
	local drop = math.max(from.Y - target.Y, aim.MinDrop)
	local g, down = aim.Gravity, aim.DownSpeed
	local time = (-down + math.sqrt(down * down + 2 * g * drop)) / g
	local across = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
	local velocity = across / time + Vector3.new(0, -down, 0)
	local gravity = Vector3.new(0, -g, 0)
	if velocity.Magnitude < 0.01 then
		return nil
	end
	spout.WorldCFrame = CFrame.lookAt(from, from + velocity)
	-- The stream and its droplets (every emitter on the spout) fly the same arc; the droplets spread a bit wider.
	for _, emitter in spout:GetChildren() do
		if emitter:IsA("ParticleEmitter") then
			local spread = if emitter == water then aim.Spread else aim.Spread * aim.DropletSpread
			emitter.EmissionDirection = Enum.NormalId.Front
			emitter.Speed = NumberRange.new(velocity.Magnitude)
			emitter.Acceleration = gravity
			emitter.Lifetime = NumberRange.new(time * 0.95, time * 1.05)
			emitter.SpreadAngle = Vector2.new(spread, spread)
			emitter.Drag = 0
			emitter.LockedToPart = false
		end
	end
	return target
end

-- Turns every emitter in it on or off (the stream, its droplets, the splash).
local function setEmitting(holder: Instance?, on: boolean)
	for _, emitter in if holder then holder:GetChildren() else {} do
		if emitter:IsA("ParticleEmitter") then
			emitter.Enabled = on
		end
	end
end

-- The splash where the water lands on the tree (ReplicatedStorage.Assets.Vfx.<Watering.Splash>): droplets bouncing
-- up and a soft mist, moved to the landing spot every frame.
local function makeSplash(): Attachment?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vfx = assets and assets:FindFirstChild("Vfx")
	local template = vfx and vfx:FindFirstChild(watering.Splash)
	if not template or not template:IsA("Attachment") then
		return nil
	end
	local splash = template:Clone()
	splash.Parent = workspace.Terrain
	return splash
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
	-- Like ClimbForAnimals treadmill bonus: it pops and its sound plays the moment it is tapped, while the server
	-- claims it.
	task.spawn(self.removeBoost, self, token, true)
	local sound = sfx(treesConfig.Boost.Sound)
	if sound then
		local click = sound:Clone()
		click.Volume = treesConfig.Boost.SoundVolume
		click.Parent = SoundService
		click:Play()
		Debris:AddItem(click, 10)
	end
	self.TreeService:ClaimBoost(token):catch(warn)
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
	-- A thicker stream: every emitter on the spout (the stream and its droplets) Thickness times its Studio size.
	local thickness = treesConfig.Watering.Thickness
	if water and thickness ~= 1 then
		for _, emitter in water.Parent:GetChildren() do
			if emitter:IsA("ParticleEmitter") then
				local points = {}
				for _, point in emitter.Size.Keypoints do
					table.insert(points, NumberSequenceKeypoint.new(point.Time, point.Value * thickness, point.Envelope * thickness))
				end
				emitter.Size = NumberSequence.new(points)
			end
		end
	end
	local entry = {
		Character = character,
		Hand = hand,
		Root = root,
		Can = can,
		Player = waterer,
		Level = waterer:GetAttribute("TreeLevel") or 1,
		Rainbow = if can then styleCan(can, waterer:GetAttribute("TreeLevel") or 1) else {},
		Tree = treeOf(waterer),
		Water = water,
		Splash = makeSplash(),
		WaterColor = water and water.Color,
		WaterRate = water and water.Rate,
		WaterSize = water and water.Size,
		Wet = 0, -- 0-1: how wet the tree's leaves look
		WetColors = {}, -- [part]: its dry colour
		LastFrame = os.clock(),
		Started = os.clock(),
		Tilt = 0,
		Sweep = 0,
		Lift = 0, -- 0-1: how far up the arm is in its swing (the water lands higher)
		Boosted = false,
	}
	-- The pour, looping while you water: under SoundService (not in a part) so it's flat and clear on any device,
	-- however far the camera is. Only your own (everyone else's would stack up in your ears).
	local pour = sfx(watering.PourSound)
	if pour and water and waterer == player then
		entry.Pour = pour:Clone()
		entry.Pour.Volume = watering.PourVolume
		entry.Pour.Looped = true
		entry.Pour.Parent = SoundService
		entry.Pour:Play()
		entry.PourVolume = entry.Pour.Volume
	end
	self.Waterers[waterer] = entry
end

-- The tree's leaves darken towards wet (amount 0-1, Juice.Wet at most), remembering their dry colours.
local function setWet(entry, amount: number)
	local tree = entry.Tree
	if not tree or not tree.Parent then
		return
	end
	local darken = treesConfig.Juice.Wet * amount
	for _, part in tree:GetDescendants() do
		if part:IsA("BasePart") and not part:FindFirstAncestor("Fruit") and not part:FindFirstAncestor("Ring") then
			local dry = entry.WetColors[part]
			if not dry then
				dry = part.Color
				entry.WetColors[part] = dry
			end
			part.Color = dry:Lerp(Color3.new(), darken)
		end
	end
end

function WateringController:stop(waterer: Player)
	local entry = self.Waterers[waterer]
	if entry then
		self.Waterers[waterer] = nil
		self:setBoosted(entry, false)
		if entry.Can then
			entry.Can:Destroy()
		end
		if entry.Pour then
			entry.Pour:Destroy()
		end
		if entry.Splash then
			entry.Splash:Destroy()
		end
		-- The leaves dry off.
		for part, dry in entry.WetColors do
			if part.Parent then
				TweenService:Create(part, TweenInfo.new(treesConfig.Juice.WetTime), { Color = dry }):Play()
			end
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
	-- Louder pouring while it's on.
	if entry.Pour and entry.PourVolume then
		entry.Pour.Volume = entry.PourVolume * (if on then treesConfig.Juice.PourBoostVolume else 1)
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
	local lowest, highest = math.huge, -math.huge
	for _, keyframe in watering.Poses do
		lowest, highest = math.min(lowest, keyframe.Shoulder), math.max(highest, keyframe.Shoulder)
	end
	entry.Lift = if highest > lowest then (shoulderDeg - lowest) / (highest - lowest) * weight else 0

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
	-- Upgraded while watering: the next design.
	local level = entry.Player:GetAttribute("TreeLevel") or 1
	if level ~= entry.Level then
		entry.Level = level
		entry.Rainbow = styleCan(can, level)
	end
	-- A Rainbow design: the body runs through every colour.
	if #entry.Rainbow > 0 then
		local colour = Color3.fromHSV((os.clock() * watering.RainbowSpeed) % 1, 0.85, 1)
		for _, part in entry.Rainbow do
			part.Color = colour
		end
	end
	if entry.Water then
		local pouring = entry.Tilt <= watering.PourTilt
		setEmitting(entry.Water.Parent, pouring)
		if not (entry.Tree and entry.Tree.Parent) then
			entry.Tree = treeOf(entry.Player) -- upgraded: a new tree model
		end
		local landing = entry.Tree and aimWater(entry.Water, entry.Tree, entry.Lift, entry.Sweep)
		if entry.Splash then
			if landing then
				entry.Splash.WorldPosition = landing
			end
			setEmitting(entry.Splash, pouring and landing ~= nil)
		end
		local juice = treesConfig.Juice
		local now = os.clock()
		local deltaTime = now - entry.LastFrame
		entry.LastFrame = now
		-- The stream is widest when the can tips furthest (the bottom of each sweep).
		if entry.WaterSize then
			-- Least and most tipped of all the poses (tilts are negative: more negative = tipped further).
			local least, most = -math.huge, math.huge
			for _, pose in watering.Poses do
				least = math.max(least, pose.Tilt)
				most = math.min(most, pose.Tilt)
			end
			if least == most then
				most = least - 1
			end
			local tipped = math.clamp((entry.Tilt - least) / (most - least), 0, 1)
			local widen = 1 + juice.StreamWiden * tipped
			if math.abs(widen - (entry.Widen or 1)) > 0.03 then
				entry.Widen = widen
				local points = {}
				for _, point in entry.WaterSize.Keypoints do
					table.insert(points, NumberSequenceKeypoint.new(point.Time, point.Value * widen))
				end
				entry.Water.Size = NumberSequence.new(points)
			end
		end
		-- The leaves soak up water while it pours.
		if pouring and landing and entry.Wet < 1 then
			entry.Wet = math.min(entry.Wet + deltaTime / juice.WetTime, 1)
			setWet(entry, entry.Wet)
		end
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
	local side = settings.Area.Sides[math.random(#settings.Area.Sides)] -- left or right, never the middle
	frame.Position = UDim2.fromScale(
		math.random() * (side.Max - side.Min) + side.Min,
		math.random() * (settings.Area.Y.Max - settings.Area.Y.Min) + settings.Area.Y.Min
	)
	local button = frame.Button
	button.Label.Text = `x{settings.Multiplier}`
	button:SetAttribute("Token", token)
	button:SetAttribute("Type", "Action")
	button:SetAttribute("Action", "ClaimWateringBoost")
	button:SetAttribute("KeycodeName", gamepadConfig.Keys.WateringBoost.Name) -- (its controller button)
	button:AddTag("GamepadLinked")
	local size = scaledSize(frame.Size, settings.Scale or 1)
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

-- Clicked: it pops like ClimbForAnimals treadmill bonus (Boost.Pop: grows and fades out). Not clicked (you got
-- up): it shrinks away.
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
	local pop = treesConfig.Boost.Pop
	local info = if claimed then TweenInfo.new(pop.Time) else TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local grow = if claimed then pop.Grow else 0
	if claimed then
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

-- The "Water" prompt on your own tree's chair (treesConfig.Chair.SitPrompt): only on your screen, moved onto the
-- new chair when the tree's upgraded, hidden while you're sitting.
function WateringController:keepSitPrompt()
	local plot = self.PlotController:GetPlot()
	local chair = plot and plot:FindFirstChild("TreeChair")
	local part = chair and (chair.PrimaryPart or chair:FindFirstChildWhichIsA("BasePart", true))
	local prompt = self.SitPrompt
	if prompt and (not part or prompt.Parent ~= part) then
		prompt:Destroy()
		prompt = nil
		self.SitPrompt = nil
	end
	if not part then
		return
	end
	if not prompt then
		local settings = treesConfig.Chair.SitPrompt
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "SitToWater"
		prompt.ActionText = settings.ActionText
		prompt.ObjectText = settings.ObjectText
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = settings.Distance
		prompt.Triggered:Connect(function()
			self.TreeService:Sit():catch(warn)
		end)
		prompt.Parent = part
		self.SitPrompt = prompt
	end
	prompt.Enabled = not player:GetAttribute("Watering")
end

function WateringController:KnitStart()
	task.spawn(function()
		while true do
			local ok, err = pcall(self.keepSitPrompt, self)
			if not ok then
				warn(`[WateringController] sit prompt: {err}`)
				task.wait(5)
			end
			task.wait(0.5)
		end
	end)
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
