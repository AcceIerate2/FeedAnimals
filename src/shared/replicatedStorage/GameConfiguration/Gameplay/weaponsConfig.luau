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
	Range: studs from the boss (along the ground) that a swing reaches.
	Price: cash to buy it. 0 = everyone owns it from the start.
	Exclusive: true = Robux only (no Price, no cash button). Give it the "Exclusive" rarity for the rainbow card.
	ProductId: Developer Product that buys it with Robux. 0 = not set up yet (the button shows
	DisplayPrice and says "coming soon").
]]
WeaponsConfig.Weapons = {
	{
		Id = "Slap",
		HitSound = { Id = "rbxassetid://511340819", Volume = 10 },
		Name = "Slap",
		Rarity = "Common",
		Icon = "rbxassetid://80701160985472",
		-- A big open-handed slap: pull it back out to the right, then whip it across the body to the left.
		Swing = {
			{ 0, "Out", {} },
			{ 0.12, "In", { Arm = 95, Sweep = -70, Elbow = 35, Wrist = -15, Twist = -30, Off = 15 } },
			{ 0.2, "Out", { Arm = 85, Sweep = 55, Elbow = 0, Wrist = 15, Twist = 28, Off = -10 } },
			{ 0.28, "InOut", { Arm = 80, Sweep = 65, Elbow = 8, Wrist = 10, Twist = 32, Off = -12 } },
			{ 0.45, "Linear", {} },
		},
		Damage = 10,
		Cooldown = 1,
		Range = 22,
		Price = 0,
		ProductId = 0,
		DisplayPrice = 0,
	},
	{
		Id = "Slipper",
		HitSound = { Id = "rbxassetid://511340819", Volume = 10 },
		Name = "Slipper",
		Rarity = "Uncommon",
		Icon = "", -- no art yet: the hotbar shows its name
		-- A slipper smack: wind it up over the head, then bring it straight down in front.
		Swing = {
			{ 0, "Out", {} },
			{ 0.14, "In", { Arm = 165, Sweep = -10, Elbow = 70, Wrist = -20, Lean = 10, Twist = -10, Off = 20 } },
			{ 0.22, "Out", { Arm = 35, Sweep = 10, Elbow = 0, Wrist = 25, Lean = -14, Twist = 8, Off = -15 } },
			{ 0.3, "InOut", { Arm = 30, Sweep = 12, Elbow = 6, Wrist = 20, Lean = -16, Twist = 10, Off = -15 } },
			{ 0.48, "Linear", {} },
		},
		Damage = 50000000000000000,
		Cooldown = 1,
		Range = 22,
		Price = 5_000,
		ProductId = 0,
		DisplayPrice = 29,
	},
	{
		Id = "FryingPan",
		HitSound = { Id = "rbxassetid://18475591658", Volume = 10 },
		Name = "Frying Pan",
		Rarity = "Uncommon",
		Icon = "", -- no art yet: the hotbar shows its name
		-- A pan bonk: lift it high, then bring it straight down on their head.
		Swing = {
			{ 0, "Out", {} },
			{ 0.14, "In", { Arm = 165, Sweep = -5, Elbow = 65, Wrist = -25, Lean = 10, Twist = -8, Off = 20 } },
			{ 0.22, "Out", { Arm = 40, Sweep = 5, Elbow = 0, Wrist = 30, Lean = -14, Twist = 6, Off = -15 } },
			{ 0.3, "InOut", { Arm = 35, Sweep = 8, Elbow = 6, Wrist = 25, Lean = -16, Twist = 8, Off = -15 } },
			{ 0.5, "Linear", {} },
		},
		Damage = 60,
		Cooldown = 1,
		Range = 22,
		Price = 15_000,
		ProductId = 0,
		DisplayPrice = 49,
	},
	{
		Id = "BaseballBat",
		HitSound = { Id = "rbxassetid://115569575216445", Volume = 10 },
		Name = "Baseball Bat",
		Rarity = "Rare",
		Icon = "", -- no art yet: the hotbar shows its name
		-- A home-run swing: wind it back behind the right shoulder, then whip it flat across the body.
		Swing = {
			{ 0, "Out", {} },
			{ 0.16, "In", { Arm = 110, Sweep = -80, Elbow = 40, Wrist = -20, Twist = -40, Off = 20 } },
			{ 0.25, "Out", { Arm = 85, Sweep = 70, Elbow = 0, Wrist = 20, Twist = 40, Off = -15 } },
			{ 0.33, "InOut", { Arm = 80, Sweep = 80, Elbow = 8, Wrist = 15, Twist = 45, Off = -15 } },
			{ 0.52, "Linear", {} },
		},
		Damage = 120,
		Cooldown = 1.1,
		Range = 23,
		Price = 30_000,
		ProductId = 0,
		DisplayPrice = 79,
	},
	{
		Id = "Broom",
		HitSound = { Id = "rbxassetid://9113593648", Volume = 10 },
		Name = "Broom",
		Rarity = "Rare",
		Icon = "", -- no art yet: the hotbar shows its name
		-- A big broom whack: haul it back over the shoulder, then sweep it down and across in front.
		Swing = {
			{ 0, "Out", {} },
			{ 0.16, "In", { Arm = 170, Sweep = -25, Elbow = 60, Wrist = -25, Lean = 12, Twist = -25, Off = 25 } },
			{ 0.26, "Out", { Arm = 40, Sweep = 35, Elbow = 0, Wrist = 30, Lean = -15, Twist = 25, Off = -20 } },
			{ 0.34, "InOut", { Arm = 35, Sweep = 40, Elbow = 6, Wrist = 25, Lean = -16, Twist = 28, Off = -20 } },
			{ 0.55, "Linear", {} },
		},
		Damage = 250,
		Cooldown = 1.2,
		Range = 24,
		Price = 50_000,
		ProductId = 0,
		DisplayPrice = 99,
	},
	{
		Id = "Kukri",
		HitSound = { Id = "rbxassetid://140462043853173", Volume = 0.7 },
		Name = "Kukri",
		Rarity = "Rare",
		Icon = "", -- no art yet: the hotbar shows its name
		-- A quick chop: cock it back by the ear, then hack it down and across.
		Swing = {
			{ 0, "Out", {} },
			{ 0.1, "In", { Arm = 150, Sweep = -35, Elbow = 70, Wrist = -30, Twist = -20, Off = 15 } },
			{ 0.17, "Out", { Arm = 50, Sweep = 45, Elbow = 5, Wrist = 30, Lean = -8, Twist = 25, Off = -10 } },
			{ 0.24, "InOut", { Arm = 45, Sweep = 50, Elbow = 10, Wrist = 25, Lean = -9, Twist = 27, Off = -10 } },
			{ 0.38, "Linear", {} },
		},
		Damage = 350,
		Cooldown = 0.8,
		Range = 22,
		Price = 75_000,
		ProductId = 0,
		DisplayPrice = 129,
	},
	{
		Id = "Sickle",
		HitSound = { Id = "rbxassetid://131133470069125", Volume = 0.7 },
		Name = "Sickle",
		Rarity = "Rare",
		Icon = "", -- no art yet: the hotbar shows its name
		-- A reaping hook: reach it out wide to the right, then rake it back across in front.
		Swing = {
			{ 0, "Out", {} },
			{ 0.14, "In", { Arm = 120, Sweep = -85, Elbow = 20, Wrist = -10, Twist = -35, Off = 20 } },
			{ 0.23, "Out", { Arm = 75, Sweep = 65, Elbow = 35, Wrist = 35, Twist = 35, Off = -15 } },
			{ 0.31, "InOut", { Arm = 70, Sweep = 72, Elbow = 40, Wrist = 30, Twist = 38, Off = -15 } },
			{ 0.5, "Linear", {} },
		},
		Damage = 450,
		Cooldown = 1,
		Range = 23,
		Price = 100_000,
		ProductId = 0,
		DisplayPrice = 149,
	},
	{
		Id = "Sword",
		HitSound = { Id = "rbxassetid://140462043853173", Volume = 0.7 },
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
		Damage = 600,
		Cooldown = 0.9,
		Range = 25,
		Price = 150_000,
		ProductId = 0,
		DisplayPrice = 199,
	},
	{
		Id = "Katana",
		HitSound = { Id = "rbxassetid://140462043853173", Volume = 0.8 },
		Name = "Katana",
		Rarity = "Epic",
		Icon = "",
		-- A samurai draw-cut: snap it up high and back, then one fast clean cut down across the body.
		Swing = {
			{ 0, "Out", {} },
			{ 0.12, "In", { Arm = 170, Sweep = -30, Elbow = 35, Wrist = -25, Lean = 10, Twist = -35, Off = 25 } },
			{ 0.18, "Out", { Arm = 30, Sweep = 70, Elbow = 0, Wrist = 20, Lean = -14, Twist = 40, Off = -20 } },
			{ 0.26, "InOut", { Arm = 25, Sweep = 75, Elbow = 4, Wrist = 15, Lean = -15, Twist = 42, Off = -20 } },
			{ 0.42, "Linear", {} },
		},
		Damage = 1_000,
		Cooldown = 0.8,
		Range = 25,
		Price = 300_000,
		ProductId = 0,
		DisplayPrice = 249,
	},
	{
		Id = "IceSword",
		HitSound = { Id = "rbxassetid://140462043853173", Volume = 0.7 },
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
		Damage = 2_000,
		Cooldown = 0.9,
		Range = 25,
		Price = 750_000,
		ProductId = 0,
		DisplayPrice = 349,
	},
	{
		Id = "Firebrand",
		HitSound = { Id = "rbxassetid://140462043853173", Volume = 0.7 },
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
		Damage = 3_500,
		Cooldown = 0.9,
		Range = 26,
		Price = 1_500_000,
		ProductId = 0,
		DisplayPrice = 449,
	},
	{
		Id = "BanHammer",
		HitSound = { Id = "rbxassetid://114303603199822", Volume = 10 },
		Name = "Ban Hammer",
		Rarity = "Legendary",
		Icon = "",
		-- The ban: heave it way back over the head, then slam it straight down.
		Swing = {
			{ 0, "Out", {} },
			{ 0.2, "In", { Arm = 180, Sweep = -5, Elbow = 55, Wrist = -35, Lean = 18, Twist = -10, Off = 30 } },
			{ 0.3, "Out", { Arm = 25, Sweep = 5, Elbow = 0, Wrist = 35, Lean = -22, Twist = 8, Off = -20 } },
			{ 0.4, "InOut", { Arm = 20, Sweep = 6, Elbow = 4, Wrist = 30, Lean = -24, Twist = 9, Off = -20 } },
			{ 0.62, "Linear", {} },
		},
		Damage = 7_500,
		Cooldown = 1.3,
		Range = 27,
		Price = 5_000_000,
		ProductId = 0,
		DisplayPrice = 799,
	},
	{
		Id = "MosquitoSpray",
		HitSound = { Id = "rbxassetid://9120561292", Volume = 0.8 },
		Name = "Mosquito Spray",
		Rarity = "Exclusive",
		Icon = "",
		-- Spray them down: point it out in front and wave it side to side.
		Swing = {
			{ 0, "Out", {} },
			{ 0.1, "InOut", { Arm = 95, Sweep = -30, Wrist = 10, Twist = -12 } },
			{ 0.25, "InOut", { Arm = 95, Sweep = 30, Wrist = 10, Twist = 12 } },
			{ 0.38, "InOut", { Arm = 95, Sweep = -10, Wrist = 10, Twist = -4 } },
			{ 0.5, "Linear", {} },
		},
		Damage = 12_000,
		Cooldown = 0.7,
		Range = 28,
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

WeaponsConfig.StarterWeapon = "Slap"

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
