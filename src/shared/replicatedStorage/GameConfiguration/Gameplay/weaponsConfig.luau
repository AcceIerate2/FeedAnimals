local WeaponsConfig = {}

--[[
	Every weapon, in the order the Weapons panel lists them (cheapest first).
	Id: saved in player data, and the tool's name in ServerStorage.Assets.Weapons.
	HitSound: plays (from the tool, so players nearby hear it) each time a swing lands on a boss or a player.
	Id is the sound asset, Volume 0-10. Leave it out to use the first Sound inside the tool instead.
	Name / Rarity: shown on its card (Rarity colours come from rarityColors).
	Icon: its picture in the hotbar ("" shows its name). Its card in the Weapons panel shows the tool itself.
	Swing: its swing, animated in code on every player's screen (CharacterMovesController), so there's nothing to
	publish. Keys: { time, easing into the next ("In", "Out", "InOut" or "Linear"), pose }. A pose's angles are in
	degrees, changes from holding it out in front: Arm (how far the right arm is raised forward: 90 straight
	out, 170 overhead), Sweep (the raised arm across the body: + to the left), Elbow / Wrist (bend, + forward),
	Twist (the upper body turning, + to the left), Lean (+ leans back), Off (the left arm raised forward), OffSweep (it
	across the body), OffElbow (its bend), Crouch (degrees the hips sink, knees bending, feet kept on the ground), Step
	(studs the body moves forward). The hit lands on its 3rd key.
	Combo: instead of one Swing, a list of moves: clicking again soon after a swing (ComboWindow) does the next one.
	Damage: taken off a boss per hit (then scaled by the player's Damage upgrade).
	Cooldown: seconds between swings.
	Range: studs from the boss's body (along the ground) that a swing reaches (at most zonesConfig.AttackPadding).
	Price: cash to buy it. 0 = everyone owns it from the start.
	Exclusive: true = Robux only (no Price, no cash button). Give it the "Exclusive" rarity for the rainbow card.
	ProductId: Developer Product that buys it with Robux. 0 = not set up yet (the button shows
	DisplayPrice and says "coming soon").
]]
-- Swings shared by several weapons. Every move: a short, tight wind-up (key 2), a fast strike that lands on key 3,
-- a beat held on the impact (key 4), then a crisp return to the guard (key 5). The body puts its weight in: the
-- hips drop (Crouch) and it steps in (Step) as it strikes, the free arm up as a guard.
local swings = {
	-- A quick overhead whack: up over the shoulder, then down in front.
	Whack = {
		{ 0, "Out", {} },
		{ 0.11, "In", { Arm = 165, Sweep = -10, Elbow = 70, Wrist = -35, Lean = 10, Twist = -12, Off = 30, OffElbow = 40, Crouch = 6 } },
		{ 0.19, "Out", { Arm = 35, Sweep = 8, Elbow = 0, Wrist = 35, Lean = -14, Twist = 10, Off = 20, OffElbow = 50, Crouch = 16, Step = 0.35 } },
		{ 0.29, "InOut", { Arm = 32, Sweep = 10, Elbow = 6, Wrist = 30, Lean = -15, Twist = 12, Off = 20, OffElbow = 50, Crouch = 16, Step = 0.35 } },
		{ 0.45, "Linear", {} },
	},
	-- A bonk: lift it high, then bring it straight down in front.
	Bonk = {
		{ 0, "Out", {} },
		{ 0.12, "In", { Arm = 160, Sweep = -5, Elbow = 65, Wrist = -25, Lean = 10, Twist = -8, Off = 30, OffElbow = 40, Crouch = 6 } },
		{ 0.21, "Out", { Arm = 40, Sweep = 5, Elbow = 0, Wrist = 30, Lean = -14, Twist = 6, Off = 20, OffElbow = 50, Crouch = 18, Step = 0.35 } },
		{ 0.31, "InOut", { Arm = 36, Sweep = 8, Elbow = 6, Wrist = 25, Lean = -16, Twist = 8, Off = 20, OffElbow = 50, Crouch = 18, Step = 0.35 } },
		{ 0.5, "Linear", {} },
	},
	-- A big flat swing: wind it back behind the right shoulder, then whip it across the body.
	Swat = {
		{ 0, "Out", {} },
		{ 0.14, "In", { Arm = 105, Sweep = -75, Elbow = 40, Wrist = -20, Twist = -38, Off = 30, OffElbow = 50, Crouch = 8 } },
		{ 0.24, "Out", { Arm = 85, Sweep = 70, Elbow = 0, Wrist = 20, Twist = 40, Off = 20, OffElbow = 60, Crouch = 16, Step = 0.3 } },
		{ 0.34, "InOut", { Arm = 80, Sweep = 78, Elbow = 8, Wrist = 15, Twist = 44, Off = 20, OffElbow = 60, Crouch = 16, Step = 0.3 } },
		{ 0.52, "Linear", {} },
	},
	-- A shovel stab: draw it back by the hip, then drive the blade forward and down, like digging in.
	Scoop = {
		{ 0, "Out", {} },
		{ 0.15, "In", { Arm = 55, Elbow = 75, Wrist = -120, Twist = -20, Lean = 6, Off = 75, OffSweep = 45, OffElbow = 40, Crouch = 8, Step = -0.15 } },
		{ 0.26, "Out", { Arm = 80, Elbow = 0, Wrist = -85, Twist = 15, Lean = -12, Off = 75, OffSweep = 45, OffElbow = 30, Crouch = 20, Step = 0.6 } },
		{ 0.42, "InOut", { Arm = 78, Elbow = 4, Wrist = -87, Twist = 16, Lean = -13, Off = 75, OffSweep = 45, OffElbow = 30, Crouch = 20, Step = 0.6 } },
		{ 0.66, "Linear", {} },
	},
	-- A heavy cleave: heave it back over the head, then slam it straight down, sinking into it.
	Cleave = {
		{ 0, "Out", {} },
		{ 0.17, "In", { Arm = 175, Sweep = -5, Elbow = 55, Wrist = -35, Lean = 16, Twist = -10, Off = 40, OffElbow = 40, Crouch = 4 } },
		{ 0.27, "Out", { Arm = 25, Sweep = 5, Elbow = 0, Wrist = 35, Lean = -22, Twist = 8, Off = 25, OffElbow = 55, Crouch = 26, Step = 0.5 } },
		{ 0.4, "InOut", { Arm = 20, Sweep = 6, Elbow = 4, Wrist = 30, Lean = -24, Twist = 9, Off = 25, OffElbow = 55, Crouch = 26, Step = 0.5 } },
		{ 0.62, "Linear", {} },
	},
}

-- Combos: clicking again soon after a swing (WeaponsConfig.ComboWindow) does the next move, round and round.
-- Tactical: tight, quick, the off hand up in a guard, every strike stepping in.
local guard = { Off = 55, OffSweep = 35, OffElbow = 75 } -- the free hand up in front of the chest
local function move(chamber, strike, timing)
	local function with(pose)
		local full = table.clone(guard)
		for key, value in pose do
			full[key] = value
		end
		return full
	end
	local settle = table.clone(strike)
	settle.Arm = (strike.Arm or 90) - 3
	settle.Elbow = (strike.Elbow or 0) + 5
	return {
		{ 0, "Out", {} },
		{ timing[1], "In", with(chamber) }, -- the tight wind-up
		{ timing[2], "Out", with(strike) }, -- the strike (the hit lands here)
		{ timing[3], "InOut", with(settle) }, -- held on the impact
		{ timing[4], "Linear", {} }, -- back on guard
	}
end
local quick = { 0.11, 0.19, 0.31, 0.5 }
local heavy = { 0.14, 0.25, 0.42, 0.66 }

-- Blades: a diagonal slash down to the left, a flat backhand back to the right, then a lunging stab.
local slashDown = move(
	{ Arm = 140, Sweep = -35, Elbow = 55, Wrist = -15, Twist = -28, Lean = 4, Crouch = 6 },
	{ Arm = 55, Sweep = 55, Elbow = 5, Wrist = 20, Twist = 32, Lean = -10, Crouch = 16, Step = 0.5 },
	quick
)
local backhand = move(
	{ Arm = 100, Sweep = 60, Elbow = 70, Wrist = -10, Twist = 30, Crouch = 8 },
	{ Arm = 85, Sweep = -60, Elbow = 5, Wrist = 15, Twist = -34, Lean = -6, Crouch = 15, Step = 0.4 },
	quick
)
local stab = move(
	{ Arm = 70, Sweep = -5, Elbow = 95, Wrist = -5, Twist = -25, Lean = 6, Crouch = 8, Step = -0.2 },
	{ Arm = 92, Sweep = 0, Elbow = 0, Wrist = 5, Twist = 22, Lean = -14, Crouch = 24, Step = 1 },
	heavy
)
-- The same, starting from the other shoulder.
local slashUp = move(
	{ Arm = 140, Sweep = 35, Elbow = 55, Wrist = -15, Twist = 28, Lean = 4, Crouch = 6 },
	{ Arm = 55, Sweep = -55, Elbow = 5, Wrist = 20, Twist = -32, Lean = -10, Crouch = 16, Step = 0.5 },
	quick
)
local forehand = move(
	{ Arm = 100, Sweep = -60, Elbow = 70, Wrist = -10, Twist = -30, Crouch = 8 },
	{ Arm = 85, Sweep = 60, Elbow = 5, Wrist = 15, Twist = 34, Lean = -6, Crouch = 15, Step = 0.4 },
	quick
)
-- A finisher straight down from overhead.
local overhead = move(
	{ Arm = 172, Sweep = -8, Elbow = 45, Wrist = -30, Twist = -10, Lean = 12, Crouch = 4 },
	{ Arm = 30, Sweep = 8, Elbow = 0, Wrist = 30, Twist = 10, Lean = -18, Crouch = 26, Step = 0.6 },
	heavy
)
-- Machete: two quick hacks, one each way.
local hack = move(
	{ Arm = 150, Sweep = -35, Elbow = 70, Wrist = -30, Twist = -20, Crouch = 6 },
	{ Arm = 50, Sweep = 45, Elbow = 5, Wrist = 30, Twist = 25, Lean = -8, Crouch = 14, Step = 0.35 },
	quick
)
local hackBack = move(
	{ Arm = 150, Sweep = 35, Elbow = 70, Wrist = -30, Twist = 20, Crouch = 6 },
	{ Arm = 50, Sweep = -45, Elbow = 5, Wrist = 30, Twist = -25, Lean = -8, Crouch = 14, Step = 0.35 },
	quick
)
-- Polearms (two hands on the shaft): jab, jab, then a deep lunge.
local twoHanded = { Off = 75, OffSweep = 45, OffElbow = 35 }
local function polearm(chamber, strike, timing)
	local keys = move(chamber, strike, timing)
	for index = 2, 4 do
		for key, value in twoHanded do
			keys[index][3][key] = value
		end
	end
	return keys
end
-- (held tools stand nearly upright: the tool points Arm + Elbow + Wrist - 20 degrees up from straight ahead, so
-- these add up to about 20 to point the prongs level at the target)
local jab = polearm(
	{ Arm = 50, Elbow = 70, Wrist = -95, Twist = -18, Crouch = 8, Step = -0.15 },
	{ Arm = 88, Elbow = 0, Wrist = -60, Twist = 12, Lean = -8, Crouch = 14, Step = 0.5 },
	quick
)
local jabHigh = polearm(
	{ Arm = 55, Elbow = 75, Wrist = -98, Twist = -18, Crouch = 8, Step = -0.15 },
	{ Arm = 98, Elbow = 0, Wrist = -72, Twist = 12, Lean = -6, Crouch = 12, Step = 0.5 },
	quick
)
local lunge = polearm(
	{ Arm = 45, Elbow = 85, Wrist = -100, Twist = -28, Lean = 6, Crouch = 10, Step = -0.3 },
	{ Arm = 92, Elbow = 0, Wrist = -56, Twist = 22, Lean = -16, Crouch = 28, Step = 1.2 },
	heavy
)

local combos = {
	Blade = { slashDown, backhand, stab },
	FrostBlade = { slashUp, forehand, stab },
	FireBlade = { slashDown, backhand, overhead },
	Machete = { hack, hackBack },
	Polearm = { jab, jabHigh, lunge },
}
WeaponsConfig.ComboWindow = 0.7 -- seconds after a swing could start again that clicking still carries the combo on

-- Every swing's whoosh, hit or miss (CharacterMovesController), from the swinger, heard within MaxDistance studs.
-- A little random pitch so repeated swings don't sound the same.
WeaponsConfig.SwingSound = {
	Id = "rbxassetid://127438224839678",
	Volume = 0.6,
	MaxDistance = 60,
	PitchMin = 0.92,
	PitchMax = 1.08,
}

-- Hit sounds.
local sounds = {
	Wood = { Id = "rbxassetid://115569575216445", Volume = 10 }, -- a wooden bonk
	Clang = { Id = "rbxassetid://18475591658", Volume = 0.5 }, -- a metal clang (Frying Pan, Shovel): the file itself is loud
	Stab = { Id = "rbxassetid://131133470069125", Volume = 0.7 },
	Blade = { Id = "rbxassetid://140462043853173", Volume = 0.7 },
	Heavy = { Id = "rbxassetid://114303603199822", Volume = 10 },
}

WeaponsConfig.Weapons = {
	{
		Id = "Stick",
		HitSound = sounds.Wood,
		Name = "Stick",
		Rarity = "Common",
		Icon = "",
		Swing = swings.Whack,
		Damage = 10,
		Cooldown = 1,
		Range = 8,
		Price = 0,
		ProductId = 0,
		DisplayPrice = 0,
	},
	{
		Id = "WoodenClub",
		HitSound = sounds.Wood,
		Name = "Wooden Club",
		Rarity = "Uncommon",
		Icon = "",
		Swing = swings.Bonk,
		Damage = 25,
		Cooldown = 1,
		Range = 8,
		Price = 3_000,
		ProductId = 3734584065,
		DisplayPrice = 19,
	},
	{
		Id = "FryingPan",
		HitSound = sounds.Clang,
		Name = "Frying Pan",
		Rarity = "Uncommon",
		Icon = "",
		Swing = swings.Bonk,
		Damage = 40,
		Cooldown = 1,
		Range = 8,
		Price = 15_000,
		ProductId = 3735289857,
		DisplayPrice = 25,
	},
	{
		Id = "BoneClub",
		HitSound = sounds.Wood,
		Name = "Bone Club",
		Rarity = "Uncommon",
		Icon = "",
		Swing = swings.Swat,
		Damage = 60,
		Cooldown = 1,
		Range = 8,
		Price = 50_000,
		ProductId = 3734584085,
		DisplayPrice = 29,
	},
	{
		Id = "Shovel",
		HitSound = sounds.Clang,
		Name = "Shovel",
		Rarity = "Rare",
		Icon = "",
		Swing = swings.Scoop,
		Damage = 150,
		Cooldown = 1.1,
		Range = 9,
		Price = 400_000,
		ProductId = 3734584107,
		DisplayPrice = 49,
	},
	{
		Id = "Scythe",
		HitSound = sounds.Blade,
		Name = "Scythe",
		Rarity = "Rare",
		Icon = "",
		Swing = swings.Swat,
		Damage = 240,
		Cooldown = 1.1,
		Range = 10,
		Price = 2_000_000,
		ProductId = 3735289977,
		DisplayPrice = 59,
	},
	{
		Id = "Pitchfork",
		HitSound = sounds.Stab,
		Name = "Pitchfork",
		Rarity = "Rare",
		Icon = "",
		Combo = combos.Polearm,
		Damage = 350,
		Cooldown = 1,
		Range = 10,
		Price = 9_000_000,
		ProductId = 3734584131,
		DisplayPrice = 79,
	},
	{
		Id = "Sledgehammer",
		HitSound = sounds.Heavy,
		Name = "Sledgehammer",
		Rarity = "Rare",
		Icon = "",
		Swing = swings.Cleave,
		Damage = 600,
		Cooldown = 1.2,
		Range = 9,
		Price = 50_000_000,
		ProductId = 3735289991,
		DisplayPrice = 89,
	},
	{
		Id = "Machete",
		HitSound = sounds.Blade,
		Name = "Machete",
		Rarity = "Rare",
		Icon = "",
		Combo = combos.Machete,
		Damage = 850,
		Cooldown = 0.8,
		Range = 8,
		Price = 300_000_000,
		ProductId = 3734584150,
		DisplayPrice = 99,
	},
	{
		Id = "Katana",
		HitSound = sounds.Blade,
		Name = "Katana",
		Rarity = "Epic",
		Icon = "",
		Combo = combos.Blade,
		Damage = 1_100,
		Cooldown = 0.8,
		Range = 10,
		Price = 1_500_000_000,
		ProductId = 3735289999,
		DisplayPrice = 119,
	},
	{
		Id = "Spear",
		HitSound = sounds.Stab,
		Name = "Spear",
		Rarity = "Epic",
		Icon = "",
		Combo = combos.Polearm,
		Damage = 3_000,
		Cooldown = 0.9,
		Range = 11,
		Price = 5_000_000_000,
		ProductId = 3734584173,
		DisplayPrice = 129,
	},
	{
		Id = "Axe",
		HitSound = sounds.Heavy,
		Name = "Axe",
		Rarity = "Epic",
		Icon = "",
		Swing = swings.Cleave,
		Damage = 7_000,
		Cooldown = 1.2,
		Range = 9,
		Price = 15_000_000_000,
		ProductId = 3734584193,
		DisplayPrice = 149,
	},
	{
		Id = "Sword",
		HitSound = sounds.Blade,
		Name = "Sword",
		Rarity = "Epic",
		Icon = "rbxasset://Textures/Sword128.png",
		Combo = combos.Blade,
		Damage = 11_000,
		Cooldown = 0.9,
		Range = 10,
		Price = 40_000_000_000,
		ProductId = 3734584210,
		DisplayPrice = 199,
	},
	{
		Id = "MorningStar",
		HitSound = sounds.Heavy,
		Name = "Morning Star",
		Rarity = "Legendary",
		Icon = "",
		Swing = swings.Bonk,
		Damage = 18_000,
		Cooldown = 1.2,
		Range = 9,
		Price = 100_000_000_000,
		ProductId = 3735290017,
		DisplayPrice = 229,
	},
	{
		Id = "IceSword",
		HitSound = sounds.Blade,
		Name = "Ice Sword",
		Rarity = "Legendary",
		Icon = "",
		Combo = combos.FrostBlade,
		Damage = 26_000,
		Cooldown = 0.9,
		Range = 10,
		Price = 250_000_000_000,
		ProductId = 3734584228,
		DisplayPrice = 249,
	},
	{
		Id = "ThunderHammer",
		HitSound = sounds.Heavy,
		Name = "Thunder Hammer",
		Rarity = "Legendary",
		Icon = "",
		Swing = swings.Cleave,
		Damage = 36_000,
		Cooldown = 1.2,
		Range = 10,
		Price = 600_000_000_000,
		ProductId = 3735290036,
		DisplayPrice = 299,
	},
	{
		Id = "Firebrand",
		HitSound = sounds.Blade,
		Name = "Firebrand",
		Rarity = "Legendary",
		Icon = "",
		Combo = combos.FireBlade,
		Damage = 55_000,
		Cooldown = 0.9,
		Range = 10,
		Price = 1_500_000_000_000,
		ProductId = 3734584245,
		DisplayPrice = 349,
	},
	{
		Id = "Trident",
		HitSound = sounds.Stab,
		Name = "Trident",
		Rarity = "Legendary",
		Icon = "",
		Combo = combos.Polearm,
		Damage = 150_000,
		Cooldown = 1,
		Range = 11,
		Price = 4_000_000_000_000,
		ProductId = 3734584264,
		DisplayPrice = 449,
	},
	{
		Id = "GoldenTrident",
		HitSound = sounds.Stab,
		Name = "Golden Trident",
		Rarity = "Exclusive",
		Icon = "",
		Combo = combos.Polearm,
		Damage = 400_000,
		Cooldown = 0.8,
		Range = 12,
		Exclusive = true,
		ProductId = 3734584288,
		DisplayPrice = 999,
	},
}

-- The "Exclusive" rarity's rainbow: its card background and rarity text, slowly turning.
WeaponsConfig.Rainbow = {
	Colors = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
		ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 160, 40)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 230, 50)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(80, 220, 80)),
		ColorSequenceKeypoint.new(0.8, Color3.fromRGB(60, 160, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 90, 255)),
	}),
	Spin = 60, -- degrees per second the gradients turn
}

-- A hit lands when the swing strikes (its 3rd key), not as it winds up (a weapon can set its own HitAt in seconds).
-- It is sent up to MaxLead seconds early, by their ping, so the boss reacts on that frame on their screen.
WeaponsConfig.Strike = { Key = 3, MaxLead = 0.12 }

-- Its moves in order (its Combo, or just its Swing).
function WeaponsConfig.Moves(weapon): { any }
	return weapon.Combo or (if weapon.Swing then { weapon.Swing } else {})
end

-- Seconds into that move (1 = its first) this weapon connects.
function WeaponsConfig.HitTime(weapon, step: number?): number
	local moves = WeaponsConfig.Moves(weapon)
	local keys = moves[math.clamp(step or 1, 1, math.max(#moves, 1))]
	local key = keys and keys[WeaponsConfig.Strike.Key]
	return weapon.HitAt or (key and key[1]) or 0
end

-- The move after lastStep, if they swing again sinceLast seconds after it (too late and it starts over).
function WeaponsConfig.NextStep(weapon, lastStep: number?, sinceLast: number): number
	local count = #WeaponsConfig.Moves(weapon)
	if count <= 1 or not lastStep or sinceLast > weapon.Cooldown + WeaponsConfig.ComboWindow then
		return 1
	end
	return lastStep % count + 1
end

WeaponsConfig.StarterWeapon = "Stick"

-- The red "Equipped" button on the card of the weapon you're holding (its face gradient and 3D edge).
WeaponsConfig.EquippedButton = {
	Gradient = ColorSequence.new(Color3.fromRGB(255, 92, 92), Color3.fromRGB(214, 30, 40)),
	Depth = Color3.fromRGB(140, 10, 20),
}

-- How much darker each Weapons panel card's rarity colour is (0 = the rarity colour, 1 = black), top and bottom.
WeaponsConfig.CardShade = { Top = 0.05, Bottom = 0.7 }

-- The 3D view of each tool on its Weapons panel card (aimed at its broadest side, long way diagonal).
WeaponsConfig.CardPreview = {
	FieldOfView = 30,
	Padding = 1, -- room around the tool (1 = its long side just fits)
	Tilt = 35, -- degrees the tool's long side leans off upright
	Turn = 0.75, -- how far the camera turns off looking straight at its broadest side (0 = straight on, flat)
	-- Lighting: it shines from behind the camera (raised by LightFromAbove: 0 = straight from the camera, 1 = 45°
	-- down), so the side you see is lit whichever way each tool is framed.
	Ambient = Color3.fromRGB(255, 255, 255),
	LightColor = Color3.fromRGB(255, 255, 255),
	LightFromAbove = 0.6,
	MeshBoost = 1.5, -- older SpecialMesh tools (sword, bat, katana...) look dull in a preview: their colour times this
	Outline = { -- the stroke round the tool
		Thickness = 4, -- pixels
		Color = Color3.fromRGB(20, 20, 25),
	},
}

-- How swings blend with the normal tool hold (CharacterMovesController).
WeaponsConfig.SwingBlend = {
	In = 0.04, -- seconds to go from holding into the swing
	Out = 0.1, -- seconds to go back to holding at its end
	Distance = 200, -- studs from your camera other players' swings and knockbacks show within
}

-- Public Methods
function WeaponsConfig.Get(weaponId: string)
	for _, weapon in WeaponsConfig.Weapons do
		if weapon.Id == weaponId then
			return weapon
		end
	end
	return nil
end

return WeaponsConfig
