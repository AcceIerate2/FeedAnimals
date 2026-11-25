local AnimalAnimationsConfig = {}

--[[
	The published animations each animal plays (on its AnimationController's Animator). Animals with the same
	skeleton share one set, so the sets are listed once below and each animal points at its set. To give one animal
	its own animation, replace its set with a table of your own (same keys).
	Idle: standing still.
	Move: walking, or swimming for the sea animals.
	Attacks: its attacks by name ({} = it has none). Any of them can be played when it attacks.
]]
local Sets = {
	FourLegs = {
		Idle = "rbxassetid://104603751660046",
		Move = "rbxassetid://93900753314155",
		Attacks = {
			Bite = "rbxassetid://92525178418992",
			Claw = "rbxassetid://96313622129799",
			Headbutt = "rbxassetid://102566092674882",
		},
	},
	Triceratops = {
		Idle = "rbxassetid://90215172577316",
		Move = "rbxassetid://102618468817793",
		Attacks = {
			Bite = "rbxassetid://100222836998508",
			Claw = "rbxassetid://105406749116463",
			Headbutt = "rbxassetid://109281095579599",
		},
	},
	TwoLegs = { -- birds and hoppers
		Idle = "rbxassetid://94833604850430",
		Move = "rbxassetid://88385192939004",
		Attacks = {},
	},
	Fish = {
		Idle = "rbxassetid://76561299587676",
		Move = "rbxassetid://135535517865747",
		Attacks = { Attack = "rbxassetid://106143006160948" },
	},
	Snake = {
		Idle = "rbxassetid://93457713081579",
		Move = "rbxassetid://88629269298681",
		Attacks = { Attack = "rbxassetid://71576042821097" },
	},
	TRex = {
		Idle = "rbxassetid://114924585974743",
		Move = "rbxassetid://85723897935994",
		Attacks = { Attack = "rbxassetid://117865332129254" },
	},
	Spinosaurus = {
		Idle = "rbxassetid://74985667808521",
		Move = "rbxassetid://119460645695778",
		Attacks = { Attack = "rbxassetid://117900588668575" },
	},
	Velociraptor = {
		Idle = "rbxassetid://99882225946097",
		Move = "rbxassetid://108984303420035",
		Attacks = { Attack = "rbxassetid://73996484118839" },
	},
	Gallimimus = {
		Idle = "rbxassetid://120183594455926",
		Move = "rbxassetid://94309699266396",
		Attacks = { Attack = "rbxassetid://134996442685988" },
	},
	Crab = {
		Idle = "rbxassetid://92895017206690",
		Move = "rbxassetid://132720657974160",
		Attacks = { Attack = "rbxassetid://98816033772180" },
	},
	Snail = {
		Idle = "rbxassetid://87555392288088",
		Move = "rbxassetid://96911688124485",
		Attacks = { Attack = "rbxassetid://104440160425505" },
	},
	Jellyfish = {
		Idle = "rbxassetid://108742667706458",
		Move = "rbxassetid://124483128087623",
		Attacks = { Attack = "rbxassetid://73767422574910" },
	},
}
-- From the packs' own saves (2026-11-25), published to the group: these rigs' bones don't match the sets above.
Sets.SmallBird = { -- Animal Pack 2.0's two-legged rig (Pigeon, Parrot, Bat, Kangaroo, Owl)
	Idle = "rbxassetid://90304668445259",
	Move = "rbxassetid://130026901519246",
	Attacks = {},
}
Sets.Cobra = { -- Animal Pack 2.0's hooded snakes: the pack's own (the snake's, moving only the tail; head stays still)
	Idle = "rbxassetid://129690524501415",
	Move = "rbxassetid://125427866082164",
	Attacks = { Attack = "rbxassetid://114896160874039" },
}
Sets.BigBird = { -- Animal Pack 4.0's birds (Cassowary, Shoebill, Muscovy Duck)
	Idle = "rbxassetid://82158214423590",
	Move = "rbxassetid://114699185645118",
	Attacks = {},
}
Sets.Amphiptere = { -- Animal Pack 4.0's serpents: one idle, each its own walk
	Idle = "rbxassetid://125366757530693",
	Move = "rbxassetid://137280138372489",
	Attacks = {},
}
Sets.Lindworm = { Idle = Sets.Amphiptere.Idle, Move = "rbxassetid://87771066277185", Attacks = {} }
Sets.Dullahan = { -- Animal Pack 4.0's rigged Dullahan
	Idle = "rbxassetid://116017449995696",
	Move = "rbxassetid://101522236842909",
	Attacks = {},
}
AnimalAnimationsConfig.Sets = Sets

-- Every animal model tagged Tag (with an AnimalId attribute) plays these on each player's screen
-- (AnimalAnimationController): on plots, in hand, hatching, in the Index and the Animals frame.
AnimalAnimationsConfig.Tag = "AnimatedAnimal"
AnimalAnimationsConfig.MaxDistance = 250 -- animals further than this from the camera pause
AnimalAnimationsConfig.FadeTime = 0.2 -- seconds to blend from standing to walking and back
-- Walking is played at whatever speed keeps their feet on the ground: a taller animal's legs are longer, so each
-- loop of its walk covers more ground and plays slower for the same speed. StridePerHeight: studs a second an
-- animal walks at normal animation speed, per stud of its height (a 4-stud bunny walking 5 studs/s = 1.25). Raise
-- it if feet look like they're running on ice, lower it if they look like they're moonwalking.
AnimalAnimationsConfig.StridePerHeight = 1.1
AnimalAnimationsConfig.MinMoveRate = 0.35 -- never slower than this (slowing to a stop)
AnimalAnimationsConfig.MaxMoveRate = 2.5 -- never faster than this (tiny animals, snakes)

-- Every animal (by its animalsConfig id) and the set it plays.
AnimalAnimationsConfig.Animals = {
	-- Four legs
	Ankylosaurus = Sets.FourLegs,
	Bear = Sets.FourLegs,
	Brachiosaurus = Sets.FourLegs,
	Bull = Sets.FourLegs,
	Bunny = Sets.FourLegs,
	Capybara = Sets.FourLegs,
	Cat = Sets.FourLegs,
	Cow = Sets.FourLegs,
	Crocodile = Sets.FourLegs,
	Elephant = Sets.FourLegs,
	Frog = Sets.FourLegs,
	Giraffe = Sets.FourLegs,
	Goat = Sets.FourLegs,
	GoldenRetriever = Sets.FourLegs,
	Gorilla = Sets.FourLegs,
	GuineaPig = Sets.FourLegs,
	Horse = Sets.FourLegs,
	Kitsune = Sets.FourLegs,
	Koala = Sets.FourLegs,
	Lion = Sets.FourLegs,
	Lizard = Sets.FourLegs,
	Llama = Sets.FourLegs,
	Mammoth = Sets.FourLegs,
	PolarBear = Sets.FourLegs,
	Pony = Sets.FourLegs,
	Tiger = Sets.FourLegs,
	Turtle = Sets.FourLegs,
	Unicorn = Sets.FourLegs,
	Wolf = Sets.FourLegs,
	Zebra = Sets.FourLegs,
	Triceratops = Sets.Triceratops,
	-- Two legs (no attack)
	Bat = Sets.SmallBird,
	Chicken = Sets.TwoLegs,
	Hamster = Sets.TwoLegs,
	Kangaroo = Sets.SmallBird,
	Ostrich = Sets.TwoLegs,
	Owl = Sets.SmallBird,
	Parrot = Sets.SmallBird,
	Pigeon = Sets.SmallBird,
	-- Sea
	Goldfish = Sets.Fish,
	Mosasaurus = Sets.Fish,
	Seal = Sets.Fish,
	Shark = Sets.Fish,
	Swordfish = Sets.Fish,
	Whale = Sets.Fish,
	Jellyfish = Sets.Jellyfish,
	Crab = Sets.Crab,
	-- Snakes
	Snake = Sets.Snake,
	Cobra = Sets.Cobra,
	TripleCobra = Sets.Cobra,
	-- Dinosaurs with their own rigs
	TRex = Sets.TRex,
	Spinosaurus = Sets.Spinosaurus,
	Velociraptor = Sets.Velociraptor,
	Gallimimus = Sets.Gallimimus,
	-- Others
	Snail = Sets.Snail,
	-- From Animal Pack 4.0 (2026-11-15): the same rigs as the sets above (quadrupeds and dogs, birds, fish, serpents).
	Quokka = Sets.FourLegs,
	Yak = Sets.FourLegs,
	AustralianCattleDog = Sets.FourLegs,
	Hyena = Sets.FourLegs,
	Chupacabra = Sets.FourLegs,
	Jackal = Sets.FourLegs,
	Caracal = Sets.FourLegs,
	Akita = Sets.FourLegs,
	Fenrir = Sets.FourLegs,
	BichonFrise = Sets.FourLegs,
	Jackalope = Sets.FourLegs,
	Raiju = Sets.FourLegs,
	MuscovyDuck = Sets.BigBird, -- the pack gives it the same bird set
	Bunyip = Sets.Velociraptor, -- the same skeleton, bone for bone
	Lindworm = Sets.Lindworm,
	Cassowary = Sets.BigBird,
	Shoebill = Sets.BigBird,
	Amphiptere = Sets.Amphiptere,
	Blobfish = Sets.Fish,
	Anglerfish = Sets.Fish,
	Dullahan = Sets.Dullahan, -- needs the rigged model (the old one has no bones)
}

-- Public Methods
function AnimalAnimationsConfig.Get(animalName: string)
	return AnimalAnimationsConfig.Animals[animalName]
end

return AnimalAnimationsConfig
