local WeaponsConfig = {}

--[[
	Every weapon, in the order the Weapons panel lists them (cheapest first).
	Id: saved in player data, and the tool's name in ServerStorage.Assets.Weapons. The first Sound anywhere in
	the tool plays (from the tool, so players nearby hear it) each time a swing lands on a boss or a player.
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
	ProductId: Developer Product that buys it with Robux. 0 = not set up yet (the button shows
	DisplayPrice and says "coming soon").
]]
WeaponsConfig.Weapons = {
	{
		Id = "Slap",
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
}

WeaponsConfig.StarterWeapon = "Slap"

-- The red "Equipped" button on the card of the weapon you're holding (its face gradient and 3D edge).
WeaponsConfig.EquippedButton = {
	Gradient = ColorSequence.new(Color3.fromRGB(255, 92, 92), Color3.fromRGB(214, 30, 40)),
	Depth = Color3.fromRGB(140, 10, 20),
}

-- How much darker each Weapons panel card's rarity colour is (0 = the rarity colour, 1 = black), top and bottom.
WeaponsConfig.CardShade = { Top = 0.25, Bottom = 0.5 }

-- The 3D view of each tool on its Weapons panel card (aimed at its broadest side, long way diagonal).
WeaponsConfig.CardPreview = {
	FieldOfView = 30,
	Padding = 1, -- room around the tool (1 = its long side just fits)
	Tilt = 35, -- degrees the tool's long side leans off upright
	Turn = 0.75, -- how far the camera turns off looking straight at its broadest side (0 = straight on, flat)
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
