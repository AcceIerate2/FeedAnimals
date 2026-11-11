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

-- How bosses move (BossAnimationController; the attack's timings are zonesConfig.BossMoves). They play their idle
-- (turning to face you and attacking over it), and their walk only while roaming (zonesConfig.Roam, on standby).
BossEffectsConfig.Animation = {
	AttackSpeed = 1, -- times its attack animation's normal speed
	WalkHold = 0.25, -- seconds it keeps walking after a roaming walk ends (so it doesn't flicker)
	FadeTime = 0.1, -- seconds to blend from its idle into the attack and back
	Distance = 250, -- studs from your camera bosses animate within (further ones hold still)
}

-- A boss's attack: its swing sound (zonesConfig.Sounds.Attack) plays from it just before the hit, so the sound
-- and the hit land together. If the hit gets you (you're within its attack range), your screen jolts and you
-- hear the impact.
BossEffectsConfig.Attack = {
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

-- The name over each boss's head, and its health bar once it's been hit (Roblox's own, from a Humanoid).
BossEffectsConfig.Overhead = {
	MaxDistance = 150, -- studs you see them from
}

BossEffectsConfig.EggTimerColor = Color3.fromRGB(255, 214, 63) -- seconds left on dropped eggs
BossEffectsConfig.RespawnTimerHeight = 14 -- studs above the zone's BossSpawn (on the ground), about over the boss

return BossEffectsConfig
