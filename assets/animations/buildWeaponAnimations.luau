-- One-time Studio builder for the weapon swings (R15). Build(name) returns a KeyframeSequence for "Slap" or
-- "Slipper"; saved to ServerStorage.RBX_ANIMSAVES.Player.<name>Swing for the Animation Editor. Publish each
-- (right-click > Save to Roblox) and put its id in weaponsConfig's SwingAnimation.
-- Only the torso, head and arms move, so walking legs keep going underneath.

-- Helper Functions
local rad = math.rad

-- R15 parts, each under the part its joint hangs from.
local tree = {
	HumanoidRootPart = { "LowerTorso" },
	LowerTorso = { "UpperTorso", "LeftUpperLeg", "RightUpperLeg" },
	UpperTorso = { "Head", "LeftUpperArm", "RightUpperArm" },
	LeftUpperArm = { "LeftLowerArm" },
	RightUpperArm = { "RightLowerArm" },
	RightLowerArm = { "RightHand" },
	LeftUpperLeg = { "LeftLowerLeg" },
	RightUpperLeg = { "RightLowerLeg" },
}

--[[
	One frame. Angles in degrees.
	Arm: how far the right arm is raised forward (0 = hanging, 90 = straight out in front, 170 = overhead).
	Sweep: turns the raised arm across the body (+ to the left, - out to the right).
	Elbow / Wrist: bend (+ forward). Twist: the upper body turning (+ to the left). Lean: + leans back.
	Off: the left arm's counter-swing.
]]
local function pose(s)
	return {
		UpperTorso = CFrame.fromEulerAnglesYXZ(rad(s.Lean), rad(s.Twist), 0),
		Head = CFrame.fromEulerAnglesYXZ(rad(-s.Lean * 0.5), rad(-s.Twist * 0.4), 0),
		RightUpperArm = CFrame.fromEulerAnglesYXZ(rad(s.Arm), rad(s.Sweep), 0),
		RightLowerArm = CFrame.Angles(rad(s.Elbow), 0, 0),
		RightHand = CFrame.Angles(rad(s.Wrist), 0, 0),
		LeftUpperArm = CFrame.Angles(rad(s.Off), 0, rad(-8)),
	}
end

-- Holding the weapon out in front, like Roblox's default tool hold.
local hold = { Arm = 90, Sweep = 0, Elbow = 0, Wrist = 0, Twist = 0, Lean = 0, Off = 0 }

local function frame(changes)
	local s = table.clone(hold)
	for key, value in changes do
		s[key] = value
	end
	return s
end

local Out, In, InOut = Enum.PoseEasingDirection.Out, Enum.PoseEasingDirection.In, Enum.PoseEasingDirection.InOut
local Cubic, Linear = Enum.PoseEasingStyle.CubicV2, Enum.PoseEasingStyle.Linear
local Quad = Cubic -- poses have no Quad easing; CubicV2 is the nearest

-- time, easing and direction (of the move to the next keyframe), pose
local swings = {
	-- A big open-handed slap: pull it back out to the right, then whip it across the body to the left.
	Slap = {
		{ 0, Quad, Out, hold },
		{ 0.12, Cubic, In, frame({ Arm = 95, Sweep = -70, Elbow = 35, Wrist = -15, Twist = -30, Off = 15 }) },
		{ 0.2, Quad, Out, frame({ Arm = 85, Sweep = 55, Elbow = 0, Wrist = 15, Twist = 28, Off = -10 }) },
		{ 0.28, Quad, InOut, frame({ Arm = 80, Sweep = 65, Elbow = 8, Wrist = 10, Twist = 32, Off = -12 }) },
		{ 0.45, Linear, Out, hold },
	},
	-- A slipper smack: wind it up over the head, then bring it straight down in front.
	Slipper = {
		{ 0, Quad, Out, hold },
		{ 0.14, Cubic, In, frame({ Arm = 165, Sweep = -10, Elbow = 70, Wrist = -20, Lean = 10, Twist = -10, Off = 20 }) },
		{ 0.22, Quad, Out, frame({ Arm = 35, Sweep = 10, Elbow = 0, Wrist = 25, Lean = -14, Twist = 8, Off = -15 }) },
		{ 0.3, Quad, InOut, frame({ Arm = 30, Sweep = 12, Elbow = 6, Wrist = 20, Lean = -16, Twist = 10, Off = -15 }) },
		{ 0.48, Linear, Out, hold },
	},
}

local Builder = {}

-- name's keyframes as { Time, Poses = { [part]: CFrame } } (the builder's preview uses these).
function Builder.Keys(name: string)
	local keys = {}
	for _, key in swings[name] do
		table.insert(keys, { Time = key[1], Poses = pose(key[4]) })
	end
	return keys
end

function Builder.Build(name: string): KeyframeSequence
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = `{name}Swing`
	sequence.Loop = false
	sequence.Priority = Enum.AnimationPriority.Action

	for _, key in swings[name] do
		local time, easing, direction, values = table.unpack(key)
		local poses = pose(values)
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = time

		local function addPoses(parentPose: Instance, partName: string)
			for _, childName in tree[partName] or {} do
				local childPose = Instance.new("Pose")
				childPose.Name = childName
				childPose.CFrame = poses[childName] or CFrame.identity
				childPose.Weight = if poses[childName] then 1 else 0
				childPose.EasingStyle = easing
				childPose.EasingDirection = direction
				childPose.Parent = parentPose
				addPoses(childPose, childName)
			end
		end

		local root = Instance.new("Pose")
		root.Name = "HumanoidRootPart"
		root.Weight = 0
		root.Parent = keyframe
		addPoses(root, "HumanoidRootPart")
		keyframe.Parent = sequence
	end

	return sequence
end

return Builder
