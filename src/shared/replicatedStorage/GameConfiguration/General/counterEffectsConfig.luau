local CounterEffectsConfig = {}

-- Shared by every counter.
CounterEffectsConfig.Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
CounterEffectsConfig.CountTime = 0.35 -- count up/down time for losses and quick repeat gains
CounterEffectsConfig.Sparkles = 8 -- symbols that burst out of the counter after a gain

-- A gain plays its sound, pops and glows the number, bursts sparkles and floats "+1.5K", all straight away.
CounterEffectsConfig.Gain = {
	Cooldown = 0.6, -- earned gains closer together than this just count up (passive income always does)
	CountTime = 0.6, -- seconds the number counts up over
}

--[[
	One entry per HUD counter, keyed by its TextLabel's name in Hud.
	DataKey: the player data value it shows.
	Prefix: put before the number ("$" for cash).
	Sparkle: the symbol that bursts out after a gain.
	GainSound / LossSound: paths under SoundService.src.Sfx.
	ChangedSignal: optional service signal to follow instead of the data, fired with (value, delay, passive);
	passive gains just count up, without the effects.
]]
CounterEffectsConfig.Counters = {
	Cash = {
		DataKey = "Cash",
		ChangedSignal = { Service = "CashService", Signal = "CashChanged" },
		Prefix = "$",
		Sparkle = "$",
		GainColor = Color3.fromRGB(89, 255, 31),
		LossColor = Color3.fromRGB(255, 63, 69),
		GainSound = "Cash/Gain",
		LossSound = "Cash/Spend",
	},
}

return CounterEffectsConfig
