-- Config
local beesConfig = require(script.Parent.beesConfig)

local ZonesConfig = {}

--[[
	One entry per zone, in the order players reach them: later zones are the harder, better ones.
	Zone: the zone's model in workspace.Zones. It needs a Ground part and a BossSpawn part lying on the
	ground with its pivot on the ground surface: the boss hovers over it, facing the way it faces.
	Rarity: the zone's rarity (Common, Uncommon, Rare, Epic or Legendary). Its boss only drops eggs of bees
	with this rarity.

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
		Odds: optional, how likely each bee of the zone's rarity is (beesConfig ids); bees left out (or every bee,
		without Odds) are equally likely. Every egg rolls on its own. An egg is named after its bee and hatches
		into it.
		Amount: how many eggs burst out of it.
		Lifetime: seconds it waits on the ground before it disappears.
]]
ZonesConfig.Zones = {
	{
		Zone = "Zone1",
		Rarity = "Common",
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
		Egg = { Odds = { Bee1 = 50, Bee2 = 30, Bee3 = 20 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone2",
		Rarity = "Uncommon",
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
		Egg = { Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone3", -- Nuclear Waste Pipe
		Rarity = "Rare",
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
		Egg = { Odds = { Bee7 = 50, Bee8 = 35, Bee9 = 15 }, Amount = 5, Lifetime = 15 },
	},
	-- Zone4 to Zone9 reuse Boss3 until they get their own boss models. With only five rarities, later zones share
	-- one and lean their egg Odds toward its better bees.
	{
		Zone = "Zone4", -- Desert
		Rarity = "Rare",
		Boss = {
			Model = "Boss3",
			Name = "Pharaoh Bee",
			Health = 400_000,
			Damage = 30,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee7 = 20, Bee8 = 35, Bee9 = 45 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone5", -- Snow
		Rarity = "Epic",
		Boss = {
			Model = "Boss3",
			Name = "Frost Bee",
			Health = 1_500_000,
			Damage = 40,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee10 = 50, Bee11 = 35, Bee12 = 15 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone6", -- Candy
		Rarity = "Epic",
		Boss = {
			Model = "Boss3",
			Name = "Gummy Bee",
			Health = 5_000_000,
			Damage = 50,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee10 = 25, Bee11 = 45, Bee12 = 30 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone7", -- Lava
		Rarity = "Epic",
		Boss = {
			Model = "Boss3",
			Name = "Magma Bee",
			Health = 15_000_000,
			Damage = 65,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee10 = 10, Bee11 = 35, Bee12 = 55 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone8", -- Ocean
		Rarity = "Legendary",
		Boss = {
			Model = "Boss3",
			Name = "Shark Bee",
			Health = 50_000_000,
			Damage = 80,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee13 = 50, Bee14 = 35, Bee15 = 15 }, Amount = 5, Lifetime = 15 },
	},
	{
		Zone = "Zone9", -- Space
		Rarity = "Legendary",
		Boss = {
			Model = "Boss3",
			Name = "Cosmic Bee",
			Health = 150_000_000,
			Damage = 100,
			FaceRadius = 80,
			HoverHeight = 1,
			AttackInterval = 2,
			RespawnTime = 10,
		},
		Egg = { Odds = { Bee13 = 20, Bee14 = 35, Bee15 = 45 }, Amount = 5, Lifetime = 15 },
	},
}

-- Players can hit each other with their weapons while both stand over the Ground of FromZone or any zone after it
-- (in the order above). Everywhere else (the spawn, plots, earlier zones) is safe.
ZonesConfig.Pvp = {
	FromZone = "Zone2",
	Range = 10, -- studs (along the ground) a swing reaches another player; bosses use the weapon's own Range
	DamageMultiplier = 1, -- times the weapon's damage (after the attacker's Damage upgrade)
}

ZonesConfig.EggSize = Vector3.new(2.2, 2.8, 2.2)
ZonesConfig.PickupDistance = 10 -- studs from the egg its prompt shows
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
-- The zone's egg odds: every bee of its rarity, weighted by Egg.Odds (1 for bees it leaves out).
function ZonesConfig.EggOdds(zone): { [string]: number }
	local odds = {}
	for beeId, bee in beesConfig.Bees do
		if bee.Rarity == zone.Rarity then
			odds[beeId] = zone.Egg.Odds and zone.Egg.Odds[beeId] or 1
		end
	end
	assert(next(odds), `[ZonesConfig] No {zone.Rarity} bees for {zone.Zone}'s eggs`)
	return odds
end

return ZonesConfig
