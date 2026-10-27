-- One-time Studio builder for the player's knockback, played when a boss stings them.
-- Returns build(): a KeyframeSequence for the R15 rig. Saved to ServerStorage.RBX_ANIMSAVES.Player.Knockback
-- for the Animation Editor; publish it (right-click > Save to Roblox) and put its id in zonesConfig's
-- KnockbackAnimation.

-- Helper Functions
local rad = math.rad

-- R15 parts, each under the part its joint hangs from.
local tree = {
	HumanoidRootPart = { "LowerTorso" },
	LowerTorso = { "UpperTorso", "LeftUpperLeg", "RightUpperLeg" },
	UpperTorso = { "Head", "LeftUpperArm", "RightUpperArm" },
	LeftUpperArm = { "LeftLowerArm" },
	RightUpperArm = { "RightLowerArm" },
	LeftUpperLeg = { "LeftLowerLeg" },
	RightUpperLeg = { "RightLowerLeg" },
}

-- One frame of the knockback: only the upper torso moves (it leans back at the waist, carrying the head and
-- arms with it), so everything else is left to whatever else is playing, like walking or holding a tool.
-- Parts missing here get no weight. Angles in degrees; + Lean tips it back.
local function pose(s)
	return {
		UpperTorso = CFrame.Angles(rad(s.Lean), rad(s.Twist), 0),
	}
end

local rest = { Lean = 0, Twist = 0 }

local function frame(changes)
	local s = table.clone(rest)
	for key, value in changes do
		s[key] = value
	end
	return s
end

-- time, easing (of the move to the next keyframe), direction, pose
local keys = {
	-- A small quick push back...
	{ 0, Enum.PoseEasingStyle.Cubic, Enum.PoseEasingDirection.Out, rest },
	{ 0.14, Enum.PoseEasingStyle.Cubic, Enum.PoseEasingDirection.InOut, frame({ Lean = 10, Twist = -3 }) },
	-- ...then eases back upright.
	{ 0.6, Enum.PoseEasingStyle.Linear, Enum.PoseEasingDirection.Out, rest },
}

-->
return function(): KeyframeSequence
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = "Knockback"
	sequence.Loop = false
	sequence.Priority = Enum.AnimationPriority.Action2

	for _, key in keys do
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
