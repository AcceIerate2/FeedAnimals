-- One-time Studio builder for the zone bosses' animations.
-- Returns { Idle = build(boss), Attack = build(boss), Death = build(boss) }: KeyframeSequences
-- for that boss's own rig. Joints are grouped by name (wings, upper limbs, forearms/claws, head, abdomen,
-- stinger, antennae), so the same motion fits every boss. Run on the templates in ServerStorage.Assets.Bosses
-- (they're at rest). Saved to ServerStorage.RBX_ANIMSAVES.<Boss>.<Boss><Idle|Attack|Death> for the Animation
-- Editor; publish each one (right-click > Save to Roblox) and put its id in zonesConfig's
-- Boss.IdleAnimation / AttackAnimation / DeathAnimation.

-- Helper Functions
local rad = math.rad
local tau = math.pi * 2

local function side(name: string): number
	return if name:sub(1, 4) == "Left" then -1 else 1
end

local function group(name: string, parent: string): string?
	if name:find("Vein") or name:find("Tip") then
		return nil
	elseif name:find("Wing") then
		return "Wing"
	elseif name:find("UpperArm") or name:find("ScytheArm") or name:find("Hip") then
		return "UpperLimb"
	elseif name:find("Forearm") or name:find("ScytheBlade") or name:find("Thigh") then
		return "LowerLimb"
	elseif name:find("Antenna") then
		return "Antenna"
	elseif name:find("^Abdomen%d") or name == "Waist" then
		return "Abdomen"
	elseif name == "Stinger" then
		return "Stinger"
	elseif name == "Neck" or (name == "Head" and parent == "Torso") then
		return "Head"
	end
	return nil
end

-- [part0 name] = { motors }
local function jointTree(boss: Model)
	local children = {}
	for _, motor in boss:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
			children[motor.Part0.Name] = children[motor.Part0.Name] or {}
			table.insert(children[motor.Part0.Name], motor)
		end
	end
	return children
end

-- One keyframe: rootPose poses the whole body, jointPose(kind, name) every grouped joint. Joints it returns
-- nil for (and ungrouped ones) get no weight, so whatever lower priority animation is playing keeps them.
-- easing/direction shape the move from this keyframe to the next.
local function makeKeyframe(
	children,
	time: number,
	easing: Enum.PoseEasingStyle,
	rootPose,
	jointPose,
	direction: Enum.PoseEasingDirection?
): Keyframe
	local keyframe = Instance.new("Keyframe")
	keyframe.Time = time

	local function addPoses(parentPose: Instance, part0: string)
		for _, motor in children[part0] or {} do
			local name = motor.Part1.Name
			local pose = Instance.new("Pose")
			pose.Name = name
			pose.EasingStyle = easing
			pose.EasingDirection = direction or Enum.PoseEasingDirection.Out
			if part0 == "HumanoidRootPart" then
				pose.CFrame = rootPose
			else
				local kind = group(name, part0)
				local cframe = kind and jointPose(kind, name)
				pose.CFrame = cframe or CFrame.identity
				pose.Weight = if cframe then 1 else 0
			end
			pose.Parent = parentPose
			addPoses(pose, name)
		end
	end

	local root = Instance.new("Pose")
	root.Name = "HumanoidRootPart"
	root.Weight = 0
	root.Parent = keyframe
	addPoses(root, "HumanoidRootPart")
	return keyframe
end

-- Hovering in place: wings beating fast, the body bobbing and swaying, limbs, head, antennae and
-- abdomen drifting a little behind it. One loop is Length seconds with Flaps wingbeats.
local function buildIdle(boss: Model): KeyframeSequence
	local length, flaps = 1.2, 8
	local children = jointTree(boss)
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = `{boss.Name}Idle`
	sequence.Loop = true
	sequence.Priority = Enum.AnimationPriority.Idle

	local steps = flaps * 2
	for step = 0, steps do
		local time = length * step / steps
		local phase = tau * step / steps
		local flap = if step % 2 == 0 then 1 else -1
		local function wave(lag: number): number
			return math.sin(phase - lag)
		end

		local rootPose = CFrame.new(0, 0.6 * wave(0), 0) * CFrame.Angles(rad(3) * math.cos(phase), 0, rad(2) * wave(0))
		local keyframe = makeKeyframe(children, time, Enum.PoseEasingStyle.Linear, rootPose, function(kind, name)
			if kind == "Wing" then
				return CFrame.Angles(0, side(name) * rad(8) * flap, side(name) * rad(25) * flap)
			elseif kind == "UpperLimb" then
				return CFrame.Angles(rad(6) * wave(0.8), 0, 0)
			elseif kind == "LowerLimb" then
				return CFrame.Angles(rad(8) * wave(1.2), 0, 0)
			elseif kind == "Head" then
				return CFrame.Angles(rad(3) * wave(0.5), 0, 0)
			elseif kind == "Antenna" then
				return CFrame.Angles(rad(10) * wave(1), 0, 0)
			elseif kind == "Abdomen" then
				return CFrame.Angles(rad(4) * wave(0.9), 0, 0)
			end
			return nil
		end)
		keyframe.Parent = sequence
	end

	return sequence
end

-- Stinger strike, snappy: rears back fast pulling its abdomen behind it, holds coiled for a beat, then snaps
-- forward in a split second whipping the abdomen under so the stinger stabs past where it's aiming, bounces
-- back off the impact, holds there, and eases home. It doesn't travel: BossController moves the boss toward
-- the player as far as they actually are (the lunge), on the same timings, so keep the two in step.
-- Only the body, abdomen, stinger and limbs move, so the idle wingbeat carries on underneath.
-- Markers: "Swing" just before the snap (its swing sound) and "Hit" on the stab (the damage, the impact).
local function buildAttack(boss: Model): KeyframeSequence
	local children = jointTree(boss)
	local snap, settle = Enum.PoseEasingStyle.Linear, Enum.PoseEasingStyle.CubicV2

	-- time, lift (studs up), lean (deg, + is backward), curl (deg per abdomen segment, + whips the stinger
	-- forward), arms, easing into the next key, its direction, marker
	-- (CubicV2, not Cubic: the old Cubic runs In and Out the wrong way round.)
	local keys = {
		{ 0, 0, 0, 0, 0, Enum.PoseEasingStyle.CubicV2, Enum.PoseEasingDirection.Out }, -- rears back fast...
		{ 0.18, 1.2, 18, -14, -26, Enum.PoseEasingStyle.Linear }, -- ...and coils a little tighter
		{ 0.28, 1.3, 20, -16, -28, snap, nil, "Swing" },
		{ 0.3, 1.3, 20, -16, -28, snap }, -- the snap: 0.05s
		{ 0.35, -1.8, -18, 24, 30, Enum.PoseEasingStyle.CubicV2, Enum.PoseEasingDirection.Out, "Hit" }, -- past it...
		{ 0.39, -1.4, -13, 19, 24, Enum.PoseEasingStyle.Linear }, -- ...knocked back off the impact
		{ 0.5, -1.3, -12, 18, 22, settle, Enum.PoseEasingDirection.InOut },
		{ 0.8, 0, 0, 0, 0, settle, Enum.PoseEasingDirection.InOut },
	}

	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = `{boss.Name}Attack`
	sequence.Loop = false
	sequence.Priority = Enum.AnimationPriority.Action

	for _, key in keys do
		local time, lift, lean, curl, arms, easing, direction, markerName = table.unpack(key)
		local rootPose = CFrame.new(0, lift, 0) * CFrame.Angles(rad(lean), 0, 0)
		local keyframe = makeKeyframe(children, time, easing or Enum.PoseEasingStyle.Linear, rootPose, function(kind, name)
			if kind == "Abdomen" then
				return CFrame.Angles(rad(curl), 0, 0)
			elseif kind == "Stinger" then
				return CFrame.Angles(rad(curl * 0.6), 0, 0)
			elseif kind == "UpperLimb" then
				return CFrame.Angles(rad(arms), 0, side(name) * rad(math.abs(arms) * 0.4))
			end
			return nil
		end, direction)
		if markerName then
			local marker = Instance.new("KeyframeMarker")
			marker.Name = markerName
			marker.Parent = keyframe
		end
		keyframe.Parent = sequence
	end

	return sequence
end

-- Dying, the cracky part: the killing hit jolts it on the spot in 0.03s and it rattles hard for a split second
-- (wings buzzing, legs scrambling). Then (the "Ragdoll" marker) BossService breaks it apart into pieces that
-- burst out and scatter, like a LEGO game.
local function buildDeath(boss: Model): KeyframeSequence
	local children = jointTree(boss)

	-- Each frame lists only what changes from rest: Lift (studs up), Tip (degrees tipped back), Roll (lean side
	-- to side), Curl/Kick (legs and abdomen curling, opposite on each side so they scramble), Flap (wing
	-- flutter angle), Head (head/antennae flop). Linear throughout, so it's instant, not eased.
	local keys = {
		{ Time = 0 },
		{ Time = 0.03, Lift = 0.6, Tip = -16, Roll = 10, Curl = -0.6, Kick = 0.5, Flap = 40, Head = -0.9 },
		{ Time = 0.06, Lift = 0.7, Tip = -13, Roll = -9, Curl = -0.5, Kick = -0.5, Flap = -40, Head = -0.7 },
		{ Time = 0.09, Lift = 0.75, Tip = -15, Roll = 8, Curl = -0.5, Kick = 0.45, Flap = 38, Head = -0.8 },
		{ Time = 0.12, Lift = 0.8, Tip = -12, Roll = -6, Curl = -0.4, Kick = -0.4, Flap = -30, Head = -0.6, Marker = "Ragdoll" },
		-- Held a little past it, so it never blends back to hovering before it goes limp.
		{ Time = 0.3, Lift = 0.8, Tip = -12, Roll = -6, Curl = -0.4, Kick = -0.4, Flap = -30, Head = -0.6 },
	}

	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = `{boss.Name}Death`
	sequence.Loop = false
	sequence.Priority = Enum.AnimationPriority.Action4

	for _, key in keys do
		local curl, kick, flap, head = key.Curl or 0, key.Kick or 0, key.Flap or 0, key.Head or 0
		local rootPose = CFrame.new(0, key.Lift or 0, 0) * CFrame.Angles(rad(key.Tip or 0), 0, rad(key.Roll or 0))
		local keyframe = makeKeyframe(children, key.Time, Enum.PoseEasingStyle.Linear, rootPose, function(kind, name)
			local s = side(name)
			local legCurl = curl + kick * s
			if kind == "Wing" then
				return CFrame.Angles(0, 0, s * rad(flap))
			elseif kind == "UpperLimb" then
				return CFrame.Angles(rad(45) * legCurl, 0, s * -rad(22) * legCurl)
			elseif kind == "LowerLimb" then
				return CFrame.Angles(rad(65) * legCurl, 0, 0)
			elseif kind == "Head" then
				return CFrame.Angles(rad(18) * head, 0, 0)
			elseif kind == "Antenna" then
				return CFrame.Angles(rad(30) * head, 0, s * rad(10) * kick)
			end
			return CFrame.Angles(rad(9) * curl, 0, 0) -- Abdomen and Stinger
		end)
		if key.Marker then
			local marker = Instance.new("KeyframeMarker")
			marker.Name = key.Marker
			marker.Parent = keyframe
		end
		keyframe.Parent = sequence
	end

	return sequence
end

-->
return {
	Idle = buildIdle,
	Attack = buildAttack,
	Death = buildDeath,
}
