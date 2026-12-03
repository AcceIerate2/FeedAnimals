local BossEffectsConfig = {}

BossEffectsConfig.Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)

-- A boss flashes red when it's hit (only where you can see it), like Kill To Save Brainrot: half see-through red,
-- no outline, for a blink.
BossEffectsConfig.HitFlash = {
	Color = Color3.fromRGB(255, 0, 0),
	FillTransparency = 0.5,
	OutlineTransparency = 1,
	HoldTime = 0.1, -- seconds it stays
	FadeTime = 0, -- then it's gone (0 = at once)
}

-- Each of your hits: an impact burst (Kill To Save Brainrot's) where it landed on the boss (its outside facing you, at
-- about your height). It grows quickly from StartShare of its Size, fading out smoothly over FadeTime.
BossEffectsConfig.HitBurst = {
	Image = "rbxassetid://18633496610",
	Size = 4, -- studs (times the boss's scale, below)
	StartShare = 0.35,
	GrowTime = 0.15,
	FadeTime = 0.3,
}
-- Its size was for enemies about Reference studs tall, so on a bigger boss it's that many times bigger (up to MaxScale).
BossEffectsConfig.Scale = { Reference = 5, MaxScale = 2.5 }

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
	WalkRate = 2, -- times the walk that would match its size (animalAnimationsConfig), or they look like they float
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

-- The damage you deal, shown on the boss. Snappy, not bubbly: it punches in a little big and snaps to size (no
-- wobble), shoots up and stops dead over RiseTime, stays solid for HoldShare of its Life, then fades quickly.
BossEffectsConfig.DamageNumber = {
	Color = Color3.fromRGB(255, 255, 255), -- under the gradient (white shows the gradient's own colours)
	Gradient = ColorSequence.new(Color3.fromRGB(255, 95, 80), Color3.fromRGB(215, 20, 30)), -- top to bottom (bright red to deep red)
	Size = UDim2.new(8, 70, 2.6, 22), -- studs (so it reads at a boss's scale) plus pixels (so it still reads far away)
	Outline = 0.12, -- black outline, scaled to the text
	Pop = 1.3, -- times its size it appears at, snapping down over PopTime
	PopTime = 0.08,
	Rise = 3, -- studs it shoots up
	RiseTime = 0.25, -- seconds to get there (then it holds still)
	Life = 0.8, -- seconds before it's gone
	HoldShare = 0.7, -- of its Life it stays solid before fading
	Spread = 0, -- how far across the boss it can appear (0 = always the middle)
}

-- The name over each boss's head, and its health bar once it's been hit (Roblox's own, from a Humanoid).
BossEffectsConfig.Overhead = {
	MaxDistance = 150, -- studs you see them from
}

BossEffectsConfig.EggTimerColor = Color3.fromRGB(255, 214, 63) -- seconds left on dropped eggs
BossEffectsConfig.RespawnTimerHeight = 14 -- studs above the zone's BossSpawn (on the ground), about over the boss
BossEffectsConfig.RespawnTimerSize = Vector2.new(18, 6.5) -- the countdown's size in studs (width, height; was 10 x 3.5: too small to notice)

return BossEffectsConfig
