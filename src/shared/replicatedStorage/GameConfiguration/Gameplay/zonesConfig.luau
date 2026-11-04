-- Config
local beesConfig = require(script.Parent.beesConfig)

local ZonesConfig = {}

--[[
	One entry per zone, in the order players reach them: later zones are the harder, better ones.
	Zone: the zone's model in workspace.Zones. It needs a Ground part and a BossSpawn part lying on the
	ground with its pivot on the ground surface: the boss hovers over it, facing the way it faces.

	Boss
		Model: the boss model in ServerStorage.Assets.Bosses.
		Name: shown on the boss bar.
		HoverHeight: studs between the ground and the boss's lowest point.
		Health: how much damage it takes to kill.
		Damage: taken off every player within its attack range (AttackPadding) each time it stings.
		FaceRadius: within this many studs of the boss, it turns to face you (on your screen).
		AttackInterval: seconds between attacks.
		RespawnTime: seconds from its death until the next one spawns.
		Its hovering, stinger strike and death are animated in code (BossAnimationController, BossMoves below),
		so there are no animations to publish.

	Egg: the eggs it drops when it dies. Players pick them up with a prompt into their (saved) egg inventory.
		Odds: the bees its eggs can hatch into (beesConfig ids, picked to suit the zone), each weighted by how
		likely it is. Every egg rolls on its own. An egg is named after its bee and hatches
		into it.
		Amount: how many eggs burst out of it.
		Lifetime: seconds it waits on the ground before it disappears.
]]
ZonesConfig.Zones = {
	{
		Zone = "Zone1", -- Meadow
		Boss = {
			Model = "Boss1",
			Name = "Scythe Bee",
			Health = 100,
			Damage = 5,
			FaceRadius = 70,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 15,
		},
		Egg = { Odds = { Bee44 = 35, Bee1 = 27, Bee4 = 18, Bee3 = 12, Bee31 = 8 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone2", -- Farm
		Boss = {
			Model = "Boss2",
			Name = "Armored Bee",
			Health = 10_000,
			Damage = 10,
			FaceRadius = 75,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 15,
		},
		Egg = { Odds = { Bee25 = 35, Bee2 = 27, Bee9 = 18, Bee46 = 12, Bee47 = 8 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone3", -- Nuclear Waste Pipe
		Boss = {
			Model = "Boss3",
			Name = "Queen Bee",
			Health = 100_000,
			Damage = 20,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee39 = 35, Bee5 = 27, Bee33 = 18, Bee49 = 12, Bee48 = 8 }, Amount = 5, Lifetime = 15 },
	},
	-- Every zone has its own boss (ServerStorage.Assets.Bosses), each one bigger than the zone before's.
	{
		Zone = "Zone4", -- Desert
		Boss = {
			Model = "Boss4",
			Name = "Pharaoh Bee",
			Health = 400_000,
			Damage = 30,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee34 = 35, Bee37 = 27, Bee11 = 18, Bee50 = 12, Bee51 = 8 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone5", -- Snow
		Boss = {
			Model = "Boss5",
			Name = "Frost Bee",
			Health = 1_500_000,
			Damage = 40,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee30 = 35, Bee13 = 27, Bee43 = 18, Bee7 = 12, Bee15 = 8 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone6", -- Candy
		Boss = {
			Model = "Boss6",
			Name = "Gummy Bee",
			Health = 5_000_000,
			Damage = 50,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee38 = 35, Bee27 = 27, Bee29 = 18, Bee10 = 12, Bee8 = 8 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone7", -- Lava
		Boss = {
			Model = "Boss7",
			Name = "Magma Bee",
			Health = 15_000_000,
			Damage = 65,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee6 = 32, Bee36 = 24, Bee52 = 16, Bee53 = 11, Bee55 = 9, Bee42 = 8 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone8", -- Ocean
		Boss = {
			Model = "Boss8",
			Name = "Shark Bee",
			Health = 50_000_000,
			Damage = 80,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee26 = 35, Bee28 = 27, Bee54 = 18, Bee45 = 12, Bee41 = 8 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone9", -- Space
		Boss = {
			Model = "Boss9",
			Name = "Cosmic Bee",
			Health = 150_000_000,
			Damage = 100,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee40 = 35, Bee35 = 27, Bee32 = 18, Bee12 = 12, Bee14 = 8 }, Amount = 5, Lifetime = 15 },
	},
}

-- Players can hit each other with their weapons while both stand over the Ground of FromZone or any zone after it
-- (in the order above). Everywhere else (the spawn, plots, earlier zones) is safe.
ZonesConfig.Pvp = {
	FromZone = "Zone2",
	Range = 10, -- studs (along the ground) a swing reaches another player; bosses use the weapon's own Range
	DamageMultiplier = 1, -- times the weapon's damage (after the attacker's Damage upgrade)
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
-- How far a boss's sting reaches, from its middle along the ground: half its widest side (X or Z, its size at
-- rest) plus this many studs. It only attacks while someone's that close.
ZonesConfig.AttackPadding = 4
-- You can only hit a boss from inside its own attack range (where it can sting you back), and your weapon's
-- Range: no hitting it from somewhere it can't reach you. This many extra studs are allowed for lag.
ZonesConfig.HitLeeway = 1
-- Boss moves, animated in code on each player's screen (BossAnimationController), timed off the server clock
-- so every player sees them together and the server deals the damage on the stab.
ZonesConfig.BossMoves = {
	AttackLength = 0.8, -- seconds the stinger strike takes
	SwingAt = 0.28, -- its swing sound, just before the snap
	HitAt = 0.35, -- the stab: the damage lands and your screen jolts
	DeathJolt = 0.12, -- seconds the killing hit jolts it before it breaks apart
}
-- A boss's sting lunges it toward you (on your screen), only as far as you are.
ZonesConfig.Lunge = {
	Reach = 6, -- studs the stinger reaches in front of it, so it stops short of you by this much
	Max = 12, -- the furthest it ever lunges
	WindUp = 1.5, -- studs it pulls back before lunging
}
-- A player's knockback when a boss stings them (or another player hits them in PvP), animated in code on every
-- screen (CharacterMovesController): their upper body is pushed back quickly, then eases upright.
ZonesConfig.Knockback = {
	Lean = 10, -- degrees it leans back at most
	Twist = -3, -- degrees it turns
	PeakAt = 0.14, -- seconds to lean all the way back
	Length = 0.6, -- seconds until it's upright again
}
-- Boss sounds, only heard up close: full volume within FullVolumeDistance studs of the boss, fading out to
-- silent at MaxDistance.
ZonesConfig.Sounds = {
	Buzz = { -- loops while it's alive
		Id = "rbxassetid://87055407636494",
		Volume = 0.6,
		FullVolumeDistance = 20,
		MaxDistance = 90,
	},
	Attack = { -- each sting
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
-- Dying, like a LEGO game: after the killing hit's jolt (its death animation) it breaks into its big pieces
-- (arms, head, wings, waist and torso, each whole), which pop a little way apart, tumbling, and drop to the
-- ground. Kept small so it's a quick, crisp break rather than an explosion. After CorpseTime the pieces fade
-- out one after another.
ZonesConfig.BreakApart = {
	Burst = 7, -- studs/s each piece pops out from the middle of its body
	Pop = 10, -- studs/s up (each piece a bit more or less, so they don't move as one)
	Push = 3, -- studs/s away from the killer
	Spin = 5, -- up to this fast each piece tumbles (radians/s, random direction)
	FadeTime = 0.35, -- seconds each piece takes to fade out
	FadeStagger = 0.5, -- seconds over which the pieces start fading, in random order
}
ZonesConfig.CorpseTime = 2 -- seconds the pieces lie scattered before they start fading

-- Public Methods
-- The zone's egg odds: its Egg.Odds, checked against beesConfig.
function ZonesConfig.EggOdds(zone): { [string]: number }
	for beeId in zone.Egg.Odds do
		assert(beesConfig.Bees[beeId], `[ZonesConfig] {zone.Zone}'s eggs name an unknown bee {beeId}`)
	end
	return zone.Egg.Odds
end

return ZonesConfig
