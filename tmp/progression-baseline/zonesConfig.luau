-- Config
local animalsConfig = require(script.Parent.animalsConfig)

local ZonesConfig = {}

--[[
	One entry per zone, in the order players reach them: later zones are the harder, better ones.
	Zone: the zone's model in workspace.Zones. It needs a Ground part and a BossSpawn part lying on the
	ground with its pivot on the ground surface: the boss stands on it, facing the way it faces.

	Boss: a giant animal.
		Animal: which animal it is (an animalsConfig id), always its Normal model (mutations are only for plot
		animals and eggs).
		Size: studs along its longest side.
		Attack: which of its attack animations it uses (animalAnimationsConfig; nil = a random one each time).
		Name: shown on the boss bar.
		HoverHeight: studs between the ground and the boss's lowest point (0 = standing on it).
		Health: how much damage it takes to kill.
		Damage: taken off every player within its attack range (AttackPadding) each time it attacks.
		FaceRadius: within this many studs of the boss, it turns to face you (on your screen).
		AttackInterval: seconds between attacks.
		RespawnTime: seconds from its death until the next one spawns.
		It plays its animal's idle and attack animations (animalAnimationsConfig, BossAnimationController).

	Egg: the eggs it drops when it dies. Players pick them up with a prompt and carry them (carryConfig, the Max Carry
	upgrade); they go into their (saved) egg inventory once they carry them out of the zones.
		Odds: the animals its eggs can hatch into (animalsConfig ids, picked to suit the zone), each weighted by how
		likely it is. Every egg rolls on its own, and rolls its own mutation and size too.
		Amount: how many eggs burst out of it.
		Lifetime: seconds it waits on the ground before it disappears.
]]
--[[
	Balance (2026-11-12, checked with a simulated solo player using these configs: fights the best boss it can kill
	in 45s, waters its tree ~30% of the time and feeds its best animals, sells what it can't use, buys upgrades):
	zones open at about 4, 11, 20, 30, 49, 67, 84 and 103 minutes and everything is maxed at about 2 hours for a
	player who saves for the big things; about 2h20 for one who always buys the cheapest thing. Something big
	(weapon, plot, tree, zone) comes every 3-10 minutes, never more than ~15. Never watering costs ~20 minutes.
	Each boss is sized for the weapon (weaponsConfig) that opens it, plus about x2.7 from the Damage upgrade, to die
	in under ~45 seconds solo: Zone 2 Bone Club, 3 Pitchfork, 4 Machete, 5 Spear, 6 Sword, 7 Ice Sword, 8 Firebrand,
	9 Trident (the Axe between them just speeds Zone 5 up). Boss Damage is about a 15th of the max health players
	have bought by then (statUpgradeConfig).
	The overall pace is animalsConfig.IncomeMultiplier; prices of weapons, plot and tree upgrades set each step.
	Keep the stat upgrades (statUpgradeConfig) from being a money pit: when they were many cheap levels growing
	steeply, players sank 5-10x more into them than into weapons and the late game took 5-6 hours.
	Zone lengths (their Ground along X, built in Studio) grow with the Speed upgrade: Zone1 is 100 studs and each
	zone after it is 15 longer (Zone9 = 220), so later zones take about as long to cross at the speed you have by
	then (Speed: +6% a level, x2.44 at its max).
]]
ZonesConfig.Zones = {
	{
		Zone = "Zone1", -- Meadow
		Boss = {
			Animal = "Bunny", -- white: it stands out on the green meadow (the Frog blended in)
			Size = 12,
			Name = "King Bunny",
			Health = 100,
			Damage = 5,
			FaceRadius = 70,
			HoverHeight = 0,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bunny = 35, Hamster = 25, GuineaPig = 17, Frog = 11, Snail = 7, Turtle = 5 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone2", -- Farm
		Boss = {
			Animal = "Bull",
			Size = 16,
			Attack = "Headbutt",
			Name = "Raging Bull",
			Health = 2_500,
			Damage = 15,
			FaceRadius = 75,
			HoverHeight = 0,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Chicken = 35, Cat = 25, GoldenRetriever = 17, Goat = 11, Cow = 7, Horse = 5 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone3", -- Nuclear Waste Pipe
		Boss = {
			Animal = "TripleCobra",
			Size = 22,
			Name = "Mutant Triple Cobra",
			Health = 15_000,
			Damage = 30,
			FaceRadius = 80,
			HoverHeight = 0,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Pigeon = 35, Bat = 25, Lizard = 17, Snake = 11, Crocodile = 7, TripleCobra = 5 }, Amount = 5, Lifetime = 15 },
	},
	-- Every zone has its own boss, each one bigger than the zone before's.
	{
		Zone = "Zone4", -- Desert
		Boss = {
			Animal = "Lion",
			Size = 26,
			Attack = "Claw",
			Name = "Desert King",
			Health = 100_000,
			Damage = 50,
			FaceRadius = 80,
			HoverHeight = 0,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Llama = 35, Ostrich = 25, Kangaroo = 17, Cobra = 11, Zebra = 7, Lion = 5 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone5", -- Snow
		Boss = {
			Animal = "Mammoth",
			Size = 26,
			Attack = "Headbutt",
			Name = "Ice Mammoth",
			Health = 250_000,
			Damage = 75,
			FaceRadius = 80,
			HoverHeight = 0,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Owl = 35, Seal = 25, Wolf = 17, Bear = 11, PolarBear = 7, Mammoth = 5 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone6", -- Candy
		Boss = {
			Animal = "Unicorn",
			Size = 26,
			Attack = "Headbutt",
			Name = "Sugar Unicorn",
			Health = 1_200_000,
			Damage = 95,
			FaceRadius = 80,
			HoverHeight = 0,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Parrot = 35, Koala = 25, Capybara = 17, Pony = 11, Kitsune = 7, Unicorn = 5 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone7", -- Lava
		Boss = {
			Animal = "TRex",
			Size = 38,
			Name = "Magma Rex",
			Health = 3_000_000,
			Damage = 115,
			FaceRadius = 80,
			HoverHeight = 0,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Gallimimus = 35, Velociraptor = 25, Ankylosaurus = 17, Triceratops = 11, Spinosaurus = 7, TRex = 5 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone8", -- Ocean
		Boss = {
			Animal = "Shark",
			Size = 42,
			Name = "Mega Shark",
			Health = 8_000_000,
			Damage = 130,
			FaceRadius = 80,
			HoverHeight = 3,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Goldfish = 35, Crab = 25, Jellyfish = 17, Swordfish = 11, Shark = 7, Whale = 5 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone9", -- Space
		Boss = {
			Animal = "Spinosaurus",
			Size = 48,
			Name = "Galaxy Spinosaurus",
			Health = 20_000_000,
			Damage = 150,
			FaceRadius = 80,
			HoverHeight = 0,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = {
			Odds = { Tiger = 35, Gorilla = 25, Bull = 17, Giraffe = 11, Elephant = 7, Brachiosaurus = 5, Mosasaurus = 3 },
			Amount = 5,
			Lifetime = 15,
		},
	},
}

-- Players can hit each other with their weapons while both stand over the Ground of FromZone or any zone after it
-- (in the order above). Everywhere else (the spawn, plots, earlier zones) is safe.
ZonesConfig.Pvp = {
	FromZone = "Zone2",
	Range = 10, -- studs (along the ground) a swing reaches another player; bosses use the weapon's own Range
	DamageMultiplier = 1, -- times the weapon's damage (after the attacker's Damage upgrade)
	MaxHitShare = 0.2, -- but a hit takes at most this share of their max health (weapons go far past player health)
}

ZonesConfig.PickupDistance = 10 -- studs from the egg its prompt shows (eggs are sized by eggsConfig.ShownSize)
-- Eggs launch out of the dead boss in an arc to a random spot around it, trailing a streak.
ZonesConfig.EggFlight = {
	Time = 0.9, -- seconds in the air
	Height = 12, -- studs the arc rises above a straight line
	MinDistance = 8, -- studs from the boss it can land
	MaxDistance = 16,
	TrailLifetime = 0.35, -- seconds the streak lasts behind it (longer = longer streak)
}
ZonesConfig.TurnSpeed = 150 -- degrees per second a boss turns to face you
-- Weapons reach their Range (weaponsConfig) from the boss's body: the box round it at rest (its HitBoxOffset /
-- HitBoxSize attributes, set when it's built), so every side of every boss, big or small, is as easy to hit.
-- Its attack reaches this many studs past its body (out to a circle round it: the server doesn't turn it to face
-- players, so it doesn't know which way it's facing). Keep it at least the longest weapon Range, so nobody can hit
-- it from where it can't hit them back.
ZonesConfig.AttackPadding = 12
-- The server checks hits the same lenient way (a circle round the body) with this many extra studs, for lag and
-- for where it's got to on its walk on your screen.
ZonesConfig.HitLeeway = 4
-- A damaged boss heals back up, like a Roblox character does: once nobody's hit it for Delay seconds it regains
-- PerSecond of its max health every second (0.01 = 1%, Roblox's own rate) until it's full again. So you can't
-- chip at it, leave, and come back to finish it.
ZonesConfig.BossRegen = { Delay = 3, PerSecond = 0.01, Interval = 0.5 }
-- Boss moves, timed off the server clock so every player sees them together and the server deals the damage
-- on the hit. Its attack animation plays from the start of the attack (BossAnimationController).
ZonesConfig.BossMoves = {
	AttackLength = 0.8, -- seconds its lunge takes (out and back)
	SwingAt = 0.28, -- its attack sound, just before the hit
	HitAt = 0.35, -- the hit: the damage lands and your screen jolts
}
-- A boss's attack is a grounded pounce (on your screen) over its attack animation: it rears back, drives a short
-- step toward you dipping its head on the hit, then settles back onto its spot. It steps only as far as you are.
ZonesConfig.Lunge = {
	Reach = 6, -- studs it reaches in front of it, so it stops short of you by this much
	Max = 3, -- the furthest it ever steps in
	WindUp = 0.8, -- studs it shifts back while rearing
	Rear = 8, -- degrees its front lifts as it rears back
	Dip = 6, -- degrees its head drops on the hit
}
-- A player's knockback when a boss hits them (or another player hits them in PvP), animated in code on every
-- screen (CharacterMovesController): their upper body is pushed back quickly, then eases upright.
ZonesConfig.Knockback = {
	Lean = 10, -- degrees it leans back at most
	Twist = -3, -- degrees it turns
	PeakAt = 0.14, -- seconds to lean all the way back
	Length = 0.6, -- seconds until it's upright again
}
-- Boss sounds, only heard up close: full volume within FullVolumeDistance studs of the boss, fading out to
-- silent at MaxDistance. An Id of "" is silent.
ZonesConfig.Sounds = {
	Ambient = { -- loops while it's alive (a growl, breathing...)
		Id = "",
		Volume = 0.6,
		FullVolumeDistance = 20,
		MaxDistance = 90,
	},
	Attack = { -- each attack
		Id = "rbxassetid://131800688834543",
		Volume = 0.8,
		FullVolumeDistance = 20,
		MaxDistance = 90,
	},
	Defeat = { -- the reward when it dies and its eggs burst out (from its BossSpawn, so it isn't cut off)
		Id = "rbxassetid://136993031050456",
		Volume = 0.9,
		FullVolumeDistance = 40,
		MaxDistance = 150,
	},
}
-- Seconds after its killing hit a boss disappears (its eggs burst out straight away).
ZonesConfig.DisappearDelay = 0.1

-- Enabled: bosses wander around their zone (walk to a random spot, stand a moment, pick another), stopping to
-- fight while anyone's in their attack range; standing, they turn to face you when you're close (FaceRadius).
-- false: they stand still on their spawn, playing their idle, turning to you and attacking anyone in range.
ZonesConfig.Roam = {
	Enabled = true,
	Radius = 35, -- studs from its BossSpawn it wanders (and never closer than this to the Ground's edge: EdgeMargin
	EdgeMargin = 4, -- plus half its own size)
	Speed = 7, -- studs per second
	Pause = { Min = 2, Max = 5 }, -- seconds it stands between walks
	StopToFight = true, -- false: it keeps wandering even with players in range
	Tick = 0.2, -- seconds between the server's checks on it
}

-- Public Methods
-- Where a boss is on its walk at this server time (its Roam attributes, set by BossService), the same on the
-- server and every screen. It eases in and out of each walk.
-- nil before it has any.
function ZonesConfig.RoamPosition(boss: Instance, now: number): Vector3?
	local from, to = boss:GetAttribute("RoamFrom"), boss:GetAttribute("RoamTo")
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return nil
	end
	local start, length = boss:GetAttribute("RoamStart") or 0, boss:GetAttribute("RoamTime") or 0
	local alpha = if length > 0 then math.clamp((now - start) / length, 0, 1) else 1
	alpha = alpha * alpha * (3 - 2 * alpha)
	return from:Lerp(to, alpha)
end

-- Whether it's partway through a walk at this server time, and which way it's going.
function ZonesConfig.RoamHeading(boss: Instance, now: number): Vector3?
	local from, to = boss:GetAttribute("RoamFrom"), boss:GetAttribute("RoamTo")
	local start, length = boss:GetAttribute("RoamStart") or 0, boss:GetAttribute("RoamTime") or 0
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or now >= start + length then
		return nil
	end
	local offset = (to - from) * Vector3.new(1, 0, 1)
	return if offset.Magnitude > 0.1 then offset.Unit else nil
end

-- How far point is from the boss's body along the ground (0 inside it), with the boss at bossCFrame (its pivot
-- as you see it). Bosses from before HitBoxSize count from their middle.
function ZonesConfig.DistanceToBoss(boss: Instance, bossCFrame: CFrame, point: Vector3): number
	local size = boss:GetAttribute("HitBoxSize")
	local offset = boss:GetAttribute("HitBoxOffset")
	if typeof(size) ~= "Vector3" then
		return ((point - bossCFrame.Position) * Vector3.new(1, 0, 1)).Magnitude
	end
	local box = bossCFrame * (if typeof(offset) == "CFrame" then offset else CFrame.identity)
	local localPoint = box:PointToObjectSpace(point)
	local x = math.max(math.abs(localPoint.X) - size.X / 2, 0)
	local z = math.max(math.abs(localPoint.Z) - size.Z / 2, 0)
	return math.sqrt(x * x + z * z)
end

-- The radius of the circle round the boss's pivot (along the ground) that its whole body fits inside, whichever
-- way it's facing.
function ZonesConfig.BossRadius(boss: Instance): number
	local size = boss:GetAttribute("HitBoxSize")
	local offset = boss:GetAttribute("HitBoxOffset")
	if typeof(size) ~= "Vector3" then
		return 0
	end
	local shift = if typeof(offset) == "CFrame" then (offset.Position * Vector3.new(1, 0, 1)).Magnitude else 0
	return math.sqrt((size.X / 2) ^ 2 + (size.Z / 2) ^ 2) + shift
end

-- The zone's egg odds: its Egg.Odds, checked against animalsConfig.
function ZonesConfig.EggOdds(zone): { [string]: number }
	for animalId in zone.Egg.Odds do
		assert(animalsConfig.Animals[animalId], `[ZonesConfig] {zone.Zone}'s eggs name an unknown animal {animalId}`)
	end
	return zone.Egg.Odds
end

return ZonesConfig
