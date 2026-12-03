-- Helpers
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-->
--[[
	Events: every Gap seconds one event runs for Length seconds, taking turns in Order (the same on every server).
	Each gives everyone its Boosts while it's on:
		EggGrowth: every egg growing on a plot grows Multiplier times as fast (its timer shows GrowthTag).
		Cash: animals earn Multiplier times the cash.
		Fruit: watering the tree gives Multiplier times the fruit.
		BossDamage: hits on bosses do Multiplier times the damage.
	And looks the part on everyone's screen: its Lighting (and Effects), its Sky (Lighting.EventSkyboxes), its
	Scene (ReplicatedStorage.Assets.Events.Scenes: weather VFX placed over the whole map) or Weather
	(ReplicatedStorage.Assets.Events.Weather: a cloud raining over each player, following them) and its Music
	(SoundService.src.Music.Events) instead of the background music. Any of those left out keeps the normal one.
]]
local EventsConfig = {}

EventsConfig.Gap = 900
EventsConfig.Length = 90 -- seconds an event lasts (unless it has its own Length)
-- The same on every server: the cycle is counted on the real clock from this moment (Unix time; any fixed number works,
-- changing it just shifts when events fall). Changing Gap / Length / Order also moves where every server is.
EventsConfig.CycleStart = 0
EventsConfig.CheckInterval = 0.25 -- seconds between event ticks (eggs grown)
EventsConfig.Order = { "Hacker", "Candy" }

-- Sounds: paths under SoundService.src.Sfx; an empty SoundId plays nothing.
EventsConfig.Sounds = {
	Whoosh = "Night/Whoosh", -- when an event starts and when it ends
}

-- How the lighting changes go in and back out.
EventsConfig.LightingTween = TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

-- What the boosts are called in the messages and descriptions.
EventsConfig.BoostNames = {
	EggGrowth = "egg growth",
	Cash = "cash",
	Fruit = "fruit",
	BossDamage = "boss damage",
}

EventsConfig.Events = {
	Hacker = {
		Name = "Glitch", -- (shown to players: "Hacked" could read as their account being hacked)
		Emoji = "💻", -- (on the tile if there's no Icon)
		Icon = "rbxassetid://106902489921154", -- the computer (vector pack: Technology/Computer Outline)
		IconScale = 0.75, -- times the tile's Icon size (this one fills its whole image)
		Boosts = { { Type = "Cash", Multiplier = 2 } },
		-- Every egg on a plot gets this Chance to turn this Mutation: the ones there when it starts at a random moment
		-- during it, one placed during it as it lands. It hatches as one, wearing its aura (MutationAuras) till it
		-- hatches. One that's already this or better is left alone.
		EggMutation = { Mutation = "Toxic", Chance = 0.5 },
		Coming = 'A glitch is coming! <font color="#FFE04A">2x cash</font>, and your eggs might turn <font color="#78FF3C">Toxic</font>!',
		Active = 'Glitch storm! <font color="#FFE04A">2x cash</font>, and your eggs might turn <font color="#78FF3C">Toxic</font>!',
		Started = "Glitch Storm!", -- the message's first words when it starts (in its BoardColors)
		-- The tile and its bubble (Top / Bottom gradient, Depth its 3D edge), and its name on the billboard (bright:
		-- it's on a dark screen).
		Colors = { Top = rgb(70, 220, 90), Bottom = rgb(20, 120, 40), Depth = rgb(8, 60, 18) },
		BoardColors = { Left = rgb(90, 255, 120), Right = rgb(170, 255, 90) },
		-- A starry night (the normal sky) glowing green at the horizon, the map kept bright.
		Lighting = {
			ClockTime = 0,
			Brightness = 3,
			Ambient = rgb(165, 185, 175),
			OutdoorAmbient = rgb(150, 180, 165),
			ExposureCompensation = 0.2,
		},
		-- Lighting's effects, by name.
		Effects = {
			ColorCorrection = { TintColor = rgb(235, 255, 240), Saturation = 0, Contrast = 0.08 },
			Atmosphere = {
				Color = rgb(70, 220, 150),
				Decay = rgb(6, 26, 22),
				Density = 0.42,
				Glare = 0.4,
				Haze = 1.6,
				Offset = 0.15,
			},
		},
		Scene = "Hacker",
		Music = "Hacker",
	},
	Candy = {
		Name = "Candy",
		Emoji = "🍬",
		Icon = "rbxassetid://103978589712522", -- the candy (vector pack: Items/Candy Outline)
		Boosts = { { Type = "Fruit", Multiplier = 2 }, { Type = "EggGrowth", Multiplier = 2 } },
		EggAura = "Lighting", -- on every growing egg while it's on (ReplicatedStorage.Assets.Events.Auras)
		-- Watering's fruit popups while it's on (your own x2 boost's golden apple wins).
		FruitPopup = { Icon = "rbxassetid://125736179260898", Color = rgb(255, 120, 200) }, -- the candy apple
		Coming = 'A candy storm is coming! <font color="#FFE04A">2x fruit</font>, and eggs grow <font color="#FFE04A">2x faster</font>!',
		Active = 'Sugar rush! <font color="#FFE04A">2x fruit</font>, and eggs grow <font color="#FFE04A">2x faster</font>!',
		Started = "Candy Storm!",
		StartedBoosts = "2x Fruit & Growth", -- (the message, shorter than listing its boosts)
		Colors = { Top = rgb(255, 130, 200), Bottom = rgb(220, 60, 150), Depth = rgb(120, 20, 80) },
		BoardColors = { Left = rgb(255, 140, 215), Right = rgb(255, 200, 120) },
		Lighting = { Brightness = 3, OutdoorAmbient = rgb(200, 190, 205), ExposureCompensation = 0.15 },
		Effects = {
			ColorCorrection = { TintColor = rgb(255, 250, 253), Saturation = 0.15, Contrast = 0.05 },
			Atmosphere = {
				Color = rgb(255, 160, 215),
				Decay = rgb(120, 55, 110),
				Density = 0.427,
				Glare = 0,
				Haze = 0,
				Offset = 1,
			},
		},
		Sky = "Candy",
		Scene = "Candy",
		Music = "Candy",
	},
}

-- The aura an egg keeps once an event's turned it a mutation (until it hatches): mutation = its aura.
EventsConfig.MutationAuras = {
	Toxic = "Toxic",
}

-- When an egg turns as it's placed: a burst of its aura's effects (Count of each, Size times its aura's) and a sound
-- (a path under SoundService.src.Sfx).
EventsConfig.TurnBurst = {
	Count = 12,
	Size = 1.5,
	Sound = "UI/Whoosh",
}

-- The growing eggs' timer tag while eggs grow faster ("6m 45s (x2)").
EventsConfig.GrowthTag = {
	Text = "(x2)",
	Color = "#FFD23C",
}

-- The event tile (StarterGui.Hud.Event: a square with the event's Icon (or IconEmoji), its Timer under it, and an
-- Info tooltip that shows while it's hovered). It only shows while an event's on; the billboard counts down to the
-- next one.
EventsConfig.Tile = {
	Press = { Scale = 0.9, Time = 0.08, Back = 0.3 }, -- pressing it squashes it to Scale, springing back over Back seconds
	TooltipGap = 6, -- pixels between the pointer and the tooltip's corner
}

-- The billboard in the world (workspace.Stands.EventBoard.Screen.Board: Title, EventName (with its Icon in IconLeft /
-- IconRight beside it), Subtitle, Timer).
EventsConfig.Board = {
	TimerColor = rgb(255, 255, 255), -- (Warning.Color once the event is close)
	Coming = { Title = "Next Event", Subtitle = "Will Start in" },
	Active = { Title = "Event Active", Subtitle = "Ends in" },
}

-- The billboard's timer turns this colour once the next event is this close.
EventsConfig.Warning = {
	Seconds = 30,
	Color = rgb(255, 70, 70),
}

-- Timer text ("04:13").
function EventsConfig.FormatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%02d:%02d", seconds // 60, seconds % 60)
end

-- Which event the cycle that's on at that time (Unix) holds, whether it's on, and when that phase ends.
-- Seconds that event lasts.
function EventsConfig.LengthOf(name: string): number
	local event = EventsConfig.Events[name]
	return event and event.Length or EventsConfig.Length
end

-- Which event the cycle that's on at that time (Unix) holds, whether it's on, and when that phase ends. (Each in
-- Order takes its turn: Gap, then the event; then the next.)
function EventsConfig.At(now: number): (string, boolean, number)
	local round = 0
	for _, name in EventsConfig.Order do
		round += EventsConfig.Gap + EventsConfig.LengthOf(name)
	end
	local into = (now - EventsConfig.CycleStart) % round
	local start = now - into -- (this round's start)
	for _, name in EventsConfig.Order do
		local length = EventsConfig.LengthOf(name)
		if into < EventsConfig.Gap then
			return name, false, start + EventsConfig.Gap
		elseif into < EventsConfig.Gap + length then
			return name, true, start + EventsConfig.Gap + length
		end
		into -= EventsConfig.Gap + length
		start += EventsConfig.Gap + length
	end
	return EventsConfig.Order[1], false, now + EventsConfig.Gap -- (never: the round covers it)
end

return EventsConfig
