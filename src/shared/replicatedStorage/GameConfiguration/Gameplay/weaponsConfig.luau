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
	Twist (the upper body turning, + to the left), Lean (+ leans back), Off (the left arm's counter-swing).
	Damage: taken off a boss per hit (then scaled by the player's Damage upgrade).
	Cooldown: seconds between swings.
	Range: studs from the boss's body (along the ground) that a swing reaches (at most zonesConfig.AttackPadding).
	Price: cash to buy it. 0 = everyone owns it from the start.
	Exclusive: true = Robux only (no Price, no cash button). Give it the "Exclusive" rarity for the rainbow card.
	ProductId: Developer Product that buys it with Robux. 0 = not set up yet (the button shows
	DisplayPrice and says "coming soon").
]]
-- Swings shared by several weapons.
local swings = {
	-- A quick backhand whack: pull it back out to the right, then whip it across the body.
	Whack = {
		{ 0, "Out", {} },
		{ 0.12, "In", { Arm = 95, Sweep = -70, Elbow = 35, Wrist = -15, Twist = -30, Off = 15 } },
		{ 0.2, "Out", { Arm = 85, Sweep = 55, Elbow = 0, Wrist = 15, Twist = 28, Off = -10 } },
		{ 0.28, "InOut", { Arm = 80, Sweep = 65, Elbow = 8, Wrist = 10, Twist = 32, Off = -12 } },
		{ 0.45, "Linear", {} },
	},
	-- A bonk: lift it high, then bring it straight down in front.
	Bonk = {
		{ 0, "Out", {} },
		{ 0.14, "In", { Arm = 165, Sweep = -5, Elbow = 65, Wrist = -25, Lean = 10, Twist = -8, Off = 20 } },
		{ 0.22, "Out", { Arm = 40, Sweep = 5, Elbow = 0, Wrist = 30, Lean = -14, Twist = 6, Off = -15 } },
		{ 0.3, "InOut", { Arm = 35, Sweep = 8, Elbow = 6, Wrist = 25, Lean = -16, Twist = 8, Off = -15 } },
		{ 0.5, "Linear", {} },
	},
	-- A big two-handed-style swing: wind it back behind the right shoulder, then whip it flat across the body.
	Swat = {
		{ 0, "Out", {} },
		{ 0.16, "In", { Arm = 110, Sweep = -80, Elbow = 40, Wrist = -20, Twist = -40, Off = 20 } },
		{ 0.25, "Out", { Arm = 85, Sweep = 70, Elbow = 0, Wrist = 20, Twist = 40, Off = -15 } },
		{ 0.33, "InOut", { Arm = 80, Sweep = 80, Elbow = 8, Wrist = 15, Twist = 45, Off = -15 } },
		{ 0.52, "Linear", {} },
	},
	-- A shovel whack: haul it back over the shoulder, then sweep it down and across in front.
	Scoop = {
		{ 0, "Out", {} },
		{ 0.16, "In", { Arm = 170, Sweep = -25, Elbow = 60, Wrist = -25, Lean = 12, Twist = -25, Off = 25 } },
		{ 0.26, "Out", { Arm = 40, Sweep = 35, Elbow = 0, Wrist = 30, Lean = -15, Twist = 25, Off = -20 } },
		{ 0.34, "InOut", { Arm = 35, Sweep = 40, Elbow = 6, Wrist = 25, Lean = -16, Twist = 28, Off = -20 } },
		{ 0.55, "Linear", {} },
	},
	-- A thrust: draw it back by the hip, elbow bent, then drive it straight out in front, leaning in.
	Thrust = {
		{ 0, "Out", {} },
		{ 0.14, "In", { Arm = 60, Sweep = -10, Elbow = 85, Wrist = -10, Lean = 6, Twist = -25, Off = 15 } },
		{ 0.22, "Out", { Arm = 95, Sweep = 5, Elbow = 0, Wrist = 10, Lean = -12, Twist = 20, Off = -15 } },
		{ 0.3, "InOut", { Arm = 92, Sweep = 5, Elbow = 4, Wrist = 8, Lean = -12, Twist = 18, Off = -15 } },
		{ 0.48, "Linear", {} },
	},
	-- A quick chop: cock it back by the ear, then hack it down and across.
	Chop = {
		{ 0, "Out", {} },
		{ 0.1, "In", { Arm = 150, Sweep = -35, Elbow = 70, Wrist = -30, Twist = -20, Off = 15 } },
		{ 0.17, "Out", { Arm = 50, Sweep = 45, Elbow = 5, Wrist = 30, Lean = -8, Twist = 25, Off = -10 } },
		{ 0.24, "InOut", { Arm = 45, Sweep = 50, Elbow = 10, Wrist = 25, Lean = -9, Twist = 27, Off = -10 } },
		{ 0.38, "Linear", {} },
	},
	-- A heavy cleave: heave it way back over the head, then slam it straight down.
	Cleave = {
		{ 0, "Out", {} },
		{ 0.2, "In", { Arm = 180, Sweep = -5, Elbow = 55, Wrist = -35, Lean = 18, Twist = -10, Off = 30 } },
		{ 0.3, "Out", { Arm = 25, Sweep = 5, Elbow = 0, Wrist = 35, Lean = -22, Twist = 8, Off = -20 } },
		{ 0.4, "InOut", { Arm = 20, Sweep = 6, Elbow = 4, Wrist = 30, Lean = -24, Twist = 9, Off = -20 } },
		{ 0.62, "Linear", {} },
	},
}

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
	Clang = { Id = "rbxassetid://18475591658", Volume = 10 }, -- a metal clang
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
		Price = 500,
		ProductId = 0,
		DisplayPrice = 19,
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
		Price = 4_000,
		ProductId = 0,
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
		Price = 16_000,
		ProductId = 0,
		DisplayPrice = 49,
	},
	{
		Id = "Pitchfork",
		HitSound = sounds.Stab,
		Name = "Pitchfork",
		Rarity = "Rare",
		Icon = "",
		Swing = swings.Thrust,
		Damage = 350,
		Cooldown = 1,
		Range = 10,
		Price = 60_000,
		ProductId = 0,
		DisplayPrice = 79,
	},
	{
		Id = "Machete",
		HitSound = sounds.Blade,
		Name = "Machete",
		Rarity = "Rare",
		Icon = "",
		Swing = swings.Chop,
		Damage = 650,
		Cooldown = 0.8,
		Range = 8,
		Price = 220_000,
		ProductId = 0,
		DisplayPrice = 99,
	},
	{
		Id = "Spear",
		HitSound = sounds.Stab,
		Name = "Spear",
		Rarity = "Epic",
		Icon = "",
		Swing = swings.Thrust,
		Damage = 1_800,
		Cooldown = 0.9,
		Range = 11,
		Price = 850_000,
		ProductId = 0,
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
		Price = 2_800_000,
		ProductId = 0,
		DisplayPrice = 149,
	},
	{
		Id = "Sword",
		HitSound = sounds.Blade,
		Name = "Sword",
		Rarity = "Epic",
		Icon = "rbxasset://Textures/Sword128.png",
		-- A diagonal slash: raise it up over the right shoulder, then cut down and across to the left hip.
		Swing = {
			{ 0, "Out", {} },
			{ 0.13, "In", { Arm = 160, Sweep = -45, Elbow = 45, Wrist = -20, Lean = 8, Twist = -30, Off = 20 } },
			{ 0.21, "Out", { Arm = 45, Sweep = 60, Elbow = 0, Wrist = 25, Lean = -10, Twist = 35, Off = -15 } },
			{ 0.29, "InOut", { Arm = 40, Sweep = 68, Elbow = 6, Wrist = 20, Lean = -12, Twist = 38, Off = -15 } },
			{ 0.46, "Linear", {} },
		},
		Damage = 11_000,
		Cooldown = 0.9,
		Range = 10,
		Price = 8_000_000,
		ProductId = 0,
		DisplayPrice = 199,
	},
	{
		Id = "IceSword",
		HitSound = sounds.Blade,
		Name = "Ice Sword",
		Rarity = "Legendary",
		Icon = "",
		-- A frosty arc: lift it over the left shoulder, then sweep it down and out to the right.
		Swing = {
			{ 0, "Out", {} },
			{ 0.14, "In", { Arm = 160, Sweep = 40, Elbow = 45, Wrist = -20, Lean = 8, Twist = 30, Off = 20 } },
			{ 0.22, "Out", { Arm = 45, Sweep = -55, Elbow = 0, Wrist = 25, Lean = -10, Twist = -30, Off = -15 } },
			{ 0.3, "InOut", { Arm = 40, Sweep = -62, Elbow = 6, Wrist = 20, Lean = -12, Twist = -33, Off = -15 } },
			{ 0.48, "Linear", {} },
		},
		Damage = 22_000,
		Cooldown = 0.9,
		Range = 10,
		Price = 45_000_000,
		ProductId = 0,
		DisplayPrice = 249,
	},
	{
		Id = "Firebrand",
		HitSound = sounds.Blade,
		Name = "Firebrand",
		Rarity = "Legendary",
		Icon = "",
		-- A blazing overhead cleave: raise it straight up, then bring it crashing down in front.
		Swing = {
			{ 0, "Out", {} },
			{ 0.15, "In", { Arm = 175, Sweep = -10, Elbow = 40, Wrist = -30, Lean = 14, Twist = -12, Off = 25 } },
			{ 0.23, "Out", { Arm = 30, Sweep = 10, Elbow = 0, Wrist = 30, Lean = -18, Twist = 10, Off = -20 } },
			{ 0.31, "InOut", { Arm = 25, Sweep = 12, Elbow = 5, Wrist = 25, Lean = -19, Twist = 12, Off = -20 } },
			{ 0.5, "Linear", {} },
		},
		Damage = 55_000,
		Cooldown = 0.9,
		Range = 10,
		Price = 210_000_000,
		ProductId = 0,
		DisplayPrice = 349,
	},
	{
		Id = "Trident",
		HitSound = sounds.Stab,
		Name = "Trident",
		Rarity = "Legendary",
		Icon = "",
		Swing = swings.Thrust,
		Damage = 150_000,
		Cooldown = 1,
		Range = 11,
		Price = 800_000_000,
		ProductId = 0,
		DisplayPrice = 449,
	},
	{
		Id = "GoldenTrident",
		HitSound = sounds.Stab,
		Name = "Golden Trident",
		Rarity = "Exclusive",
		Icon = "",
		Swing = swings.Thrust,
		Damage = 400_000,
		Cooldown = 0.8,
		Range = 12,
		Exclusive = true,
		ProductId = 0,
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
