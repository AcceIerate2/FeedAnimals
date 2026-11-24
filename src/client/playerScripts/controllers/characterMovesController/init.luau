-- Roblox Services
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local weaponsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.weaponsConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)

-- Essentials
local player = Players.LocalPlayer
local random = Random.new()
local blend = weaponsConfig.SwingBlend
local knockback = zonesConfig.Knockback
local rad = math.rad
local easings = {
	Linear = function(a: number): number
		return a
	end,
	Out = function(a: number): number
		return 1 - (1 - a) ^ 3
	end,
	In = function(a: number): number
		return a ^ 3
	end,
	InOut = function(a: number): number
		return if a < 0.5 then 4 * a ^ 3 else 1 - (-2 * a + 2) ^ 3 / 2
	end,
}
-- The R15 joints a swing moves, by the part they move.
local jointNames = {
	UpperTorso = "Waist",
	Head = "Neck",
	RightUpperArm = "RightShoulder",
	RightLowerArm = "RightElbow",
	RightHand = "RightWrist",
	LeftUpperArm = "LeftShoulder",
	LeftLowerArm = "LeftElbow",
}
-- The legs, bent on top of whatever they're doing (walking included) when a swing crouches.
local legJoints = {
	{ Part = "RightUpperLeg", Joint = "RightHip", Bend = 1 },
	{ Part = "RightLowerLeg", Joint = "RightKnee", Bend = -2 },
	{ Part = "RightFoot", Joint = "RightAnkle", Bend = 1 },
	{ Part = "LeftUpperLeg", Joint = "LeftHip", Bend = 1 },
	{ Part = "LeftLowerLeg", Joint = "LeftKnee", Bend = -2 },
	{ Part = "LeftFoot", Joint = "LeftAnkle", Bend = 1 },
}

-- Helper Functions
-- A joint we can pose: R15 characters use Motor6Ds, or AnimationConstraints with Roblox's newer avatar joints.
local function poseable(joint: Instance?): boolean
	return joint ~= nil and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint"))
end

-- A swing pose (weaponsConfig: changes from holding it out in front) as each joint's turn.
local function posed(changes)
	local arm, sweep = changes.Arm or 90, changes.Sweep or 0
	local lean, twist = changes.Lean or 0, changes.Twist or 0
	return {
		UpperTorso = CFrame.fromEulerAnglesYXZ(rad(lean), rad(twist), 0),
		Head = CFrame.fromEulerAnglesYXZ(rad(-lean * 0.5), rad(-twist * 0.4), 0),
		RightUpperArm = CFrame.fromEulerAnglesYXZ(rad(arm), rad(sweep), 0),
		RightLowerArm = CFrame.Angles(rad(changes.Elbow or 0), 0, 0),
		RightHand = CFrame.Angles(rad(changes.Wrist or 0), 0, 0),
		LeftUpperArm = CFrame.fromEulerAnglesYXZ(rad(changes.Off or 0), rad(-(changes.OffSweep or 0)), rad(-8)),
		LeftLowerArm = CFrame.Angles(rad(changes.OffElbow or 0), 0, 0),
	}
end

-- Each weapon's moves, each as { { Time, Ease, Poses, Crouch, Step } }, worked out once.
local swings = {}
for _, weapon in weaponsConfig.Weapons do
	local moves = {}
	for _, move in weaponsConfig.Moves(weapon) do
		local keys = {}
		for _, key in move do
			local pose = key[3]
			table.insert(keys, {
				Time = key[1],
				Ease = easings[key[2]] or easings.Linear,
				Poses = posed(pose),
				Crouch = pose.Crouch or 0,
				Step = pose.Step or 0,
			})
		end
		table.insert(moves, keys)
	end
	if #moves > 0 then
		swings[weapon.Id] = moves
	end
end

-->
-- Players' swings and knockbacks, animated in code on this screen (no animations to publish): every R15
-- character near the camera, from its SwingAt / SwingWeapon and KnockbackAt attributes (server time, set by
-- WeaponService and BossService). Your own swing starts here straight away (PlaySwing). Each frame, after the
-- character's own animations, the swing takes over the torso, head and arms (blended in and out of how they're
-- holding the tool), and the knockback tips the upper body back on top of whatever it's doing.
local CharacterMovesController = knit.CreateController({
	Name = "CharacterMovesController",
	Local = nil, -- { At, Weapon, Step } of your own swing, started here before the server hears of it
	Legs = setmetatable({}, { __mode = "k" }), -- [character]: its thigh + shin length (for crouching on the spot)
})

-- Public Methods
-- Starts a swing on your own character now (the server tells everyone else). step: which move of its combo.
function CharacterMovesController:PlaySwing(character: Model?, weaponId: string, step: number?)
	if character == player.Character then
		self.Local = { At = workspace:GetServerTimeNow(), Weapon = weaponId, Step = step or 1 }
		self:whoosh(character)
	end
end

-- The swing's whoosh (weaponsConfig.SwingSound) from the character, heard by those nearby.
function CharacterMovesController:whoosh(character: Model?)
	local settings = weaponsConfig.SwingSound
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not settings or settings.Id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "SwingWhoosh"
	sound.SoundId = settings.Id
	sound.Volume = settings.Volume
	sound.RollOffMaxDistance = settings.MaxDistance
	sound.PlaybackSpeed = random:NextNumber(settings.PitchMin, settings.PitchMax)
	sound.Parent = root
	sound:Play()
	Debris:AddItem(sound, 3)
end

-- Everyone else's swings (the server sets SwingAt on their character) whoosh on this screen too.
function CharacterMovesController:watchSwings(other: Player)
	if other == player then
		return
	end
	local function watch(character: Model)
		character:GetAttributeChangedSignal("SwingAt"):Connect(function()
			if character:GetAttribute("SwingAt") then
				self:whoosh(character)
			end
		end)
	end
	if other.Character then
		watch(other.Character)
	end
	other.CharacterAdded:Connect(watch)
end

-- Private Methods
-- The swing on this character right now: its weapon's keys and how far in, or nil.
function CharacterMovesController:currentSwing(character: Model, now: number)
	local at, weaponId = character:GetAttribute("SwingAt"), character:GetAttribute("SwingWeapon")
	local step = character:GetAttribute("SwingStep") or 1
	-- Your own swing starts the moment you click; the server's echo of it (a moment later) doesn't restart it.
	local mine = character == player.Character and self.Local
	if mine and (not at or at < mine.At + 0.5) then
		at, weaponId, step = mine.At, mine.Weapon, mine.Step
	end
	local moves = weaponId and swings[weaponId]
	local keys = moves and moves[math.clamp(step, 1, #moves)]
	if not at or not keys then
		return nil
	end
	local t = now - at
	if t < 0 or t >= keys[#keys].Time then
		return nil
	end
	return keys, t
end

function CharacterMovesController:animate(character: Model, now: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 or humanoid.Health <= 0 then
		return
	end

	local keys, t = self:currentSwing(character, now)
	if keys then
		local length = keys[#keys].Time
		local weight = math.min(t / blend.In, 1) * math.min((length - t) / blend.Out, 1)
		local a, b, alpha = keys[1], keys[1], 0
		for index = 1, #keys - 1 do
			if t < keys[index + 1].Time then
				a, b = keys[index], keys[index + 1]
				alpha = a.Ease((t - a.Time) / (b.Time - a.Time))
				break
			end
		end
		for partName, jointName in jointNames do
			local part = character:FindFirstChild(partName)
			local joint = part and part:FindFirstChild(jointName)
			if poseable(joint) then
				local pose = a.Poses[partName]:Lerp(b.Poses[partName], alpha)
				joint.Transform = joint.Transform:Lerp(pose, weight)
			end
		end
		-- Its weight: the hips sink (knees bending, so the feet stay put) and it steps in.
		local crouch = (a.Crouch + (b.Crouch - a.Crouch) * alpha) * weight
		local step = (a.Step + (b.Step - a.Step) * alpha) * weight
		if crouch ~= 0 or step ~= 0 then
			self:brace(character, rad(crouch), step)
		end
	end

	local knockedAt = character:GetAttribute("KnockbackAt")
	local since = if knockedAt then now - knockedAt else math.huge
	if since >= 0 and since < knockback.Length then
		local amount = if since < knockback.PeakAt
			then easings.Out(since / knockback.PeakAt)
			else 1 - easings.InOut((since - knockback.PeakAt) / (knockback.Length - knockback.PeakAt))
		local upper = character:FindFirstChild("UpperTorso")
		local waist = upper and upper:FindFirstChild("Waist")
		if poseable(waist) then
			waist.Transform *= CFrame.Angles(rad(knockback.Lean) * amount, rad(knockback.Twist) * amount, 0)
		end
	end
end

-- Bends the legs by that angle (hips and ankles one way, knees twice the other) and lowers the body to match, so
-- the feet stay on the ground; and moves the body forward that many studs.
function CharacterMovesController:brace(character: Model, angle: number, step: number)
	local lower = character:FindFirstChild("LowerTorso")
	local root = lower and lower:FindFirstChild("Root")
	if not poseable(root) then
		return
	end
	local legs = self.Legs[character]
	if not legs then
		local thigh, shin = character:FindFirstChild("RightUpperLeg"), character:FindFirstChild("RightLowerLeg")
		legs = if thigh and shin and thigh:IsA("BasePart") and shin:IsA("BasePart") then thigh.Size.Y + shin.Size.Y else 2
		self.Legs[character] = legs
	end
	for _, leg in legJoints do
		local part = character:FindFirstChild(leg.Part)
		local joint = part and part:FindFirstChild(leg.Joint)
		if poseable(joint) then
			joint.Transform *= CFrame.Angles(angle * leg.Bend, 0, 0)
		end
	end
	root.Transform = CFrame.new(0, -legs * (1 - math.cos(angle)), -step) * root.Transform
end

-- LifeCycle
function CharacterMovesController:KnitStart()
	for _, other in Players:GetPlayers() do
		self:watchSwings(other)
	end
	Players.PlayerAdded:Connect(function(other: Player)
		self:watchSwings(other)
	end)
	-- After the characters' own animations, before physics, so it's on top of them this frame.
	RunService.PreSimulation:Connect(function()
		local camera = workspace.CurrentCamera
		local now = workspace:GetServerTimeNow()
		for _, other in Players:GetPlayers() do
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and (other == player or (root.Position - camera.CFrame.Position).Magnitude <= blend.Distance) then
				-- One character going wrong mustn't stop the others.
				local ok, err = pcall(self.animate, self, character, now)
				if not ok and not self.Warned then
					self.Warned = true
					warn(`[CharacterMovesController] {character:GetFullName()}: {err}`)
				end
			end
		end
	end)
end

return CharacterMovesController
