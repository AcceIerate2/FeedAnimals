local BossEffectsConfig = {}

BossEffectsConfig.Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)

-- A boss flashes red when it's hit (only where you can see it), then fades back.
BossEffectsConfig.HitFlash = {
	Color = Color3.fromRGB(255, 35, 35),
	FillTransparency = 0.3,
	OutlineTransparency = 0.2,
	HoldTime = 0.06, -- seconds before it starts fading
	FadeTime = 0.25,
}

-- A boss reacts to each hit on the spot, with no wind-up: its animation freezes for a split second, it's jolted
-- away from you tilting back, rattles for a moment, then wobbles back into place (a spring that dies out, so it
-- never jumps back).
BossEffectsConfig.HitReaction = {
	Tilt = 14, -- degrees it rocks back (its top away from you) on the frame it's hit
	Push = 0.7, -- studs it's shoved away from you
	Wobble = 6, -- times a second it rocks back and forth while settling
	Settle = 14, -- how quickly it settles (higher = sooner; it's still after about 4.6 / Settle seconds)
	Shake = 0.25, -- studs it rattles around right after the hit
	ShakeTime = 0.12, -- seconds the rattle lasts
	HitStop = 0.05, -- seconds its animation freezes on impact (0 = off)
}

-- How bosses move, in code (BossAnimationController; the strike's and death's timings are zonesConfig.BossMoves).
BossEffectsConfig.Animation = {
	HoverTime = 1.2, -- seconds for one bob up and down
	Bob = 0.6, -- studs it bobs
	Wingbeats = 6.7, -- wingbeats a second
	WingAngle = 25, -- degrees each wing flaps each way
	BlendIn = 0.05, -- seconds to go from hovering into the strike
	BlendOut = 0.15, -- seconds to go back to hovering at its end
	Distance = 250, -- studs from your camera bosses animate within (further ones hold still)
}

-- A boss's sting: its swing sound (zonesConfig.Sounds.Attack) plays from it just before the stab, so the sound
-- and the snap land together. If the stab gets you (you're within its attack range), your screen jolts and you
-- hear the impact.
BossEffectsConfig.Sting = {
	ImpactSound = "General/Thud", -- under SoundService.src.Sfx
	ImpactVolume = 0.7,
	Shake = { -- a sharp jolt that dies off quickly (RbxCameraShaker)
		Magnitude = 2.2,
		Roughness = 14,
		FadeIn = 0, -- seconds (0 = full strength at once)
		FadeOut = 0.35, -- seconds
	},
}

-- The damage you deal, shown on the boss: full size, it floats up while fading out evenly over its Life.
BossEffectsConfig.DamageNumber = {
	Color = Color3.fromRGB(255, 255, 255),
	Size = UDim2.fromScale(6, 2), -- studs, so it reads at a boss's scale
	Outline = 0.08, -- black outline, scaled to the text
	Rise = 4, -- studs it floats up
	Life = 0.9, -- seconds before it's gone
	Spread = 0, -- how far across the boss it can appear (0 = always the middle)
}

BossEffectsConfig.EggTimerColor = Color3.fromRGB(255, 214, 63) -- seconds left on dropped eggs
BossEffectsConfig.RespawnTimerHeight = 14 -- studs above the zone's BossSpawn (on the ground), about where the boss hovers

return BossEffectsConfig
