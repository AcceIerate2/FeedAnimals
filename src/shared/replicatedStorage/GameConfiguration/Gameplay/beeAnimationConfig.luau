local BeeAnimationConfig = {}

--[[
	Idle hover animation for bee models tagged "AnimatedBee". It moves the bee's Motor6Ds (named after the
	part they drive: Torso, Head, LeftWing, RightWing, LeftAntenna, RightAntenna, LeftArm, RightArm, LeftLeg,
	RightLeg), so any bee rigged like Beebasic animates. Angles are in degrees, speeds in cycles per second.
]]
BeeAnimationConfig.Tag = "AnimatedBee"
BeeAnimationConfig.MaxDistance = 250 -- bees further than this from the camera stop animating

BeeAnimationConfig.Wings = {
	Speed = 7, -- flaps per second
	Angle = 35, -- swing up and down from the middle
	Raise = 12, -- the middle of the swing, above flat
}

BeeAnimationConfig.Hover = {
	Speed = 0.8,
	Height = 0.35, -- studs the body bobs up and down
	Pitch = 4, -- nose up/down with the bob
	Roll = 3, -- side to side sway
}

-- Follow the body's bob, a little behind it.
BeeAnimationConfig.Head = { Angle = 4, Lag = 0.6 }
BeeAnimationConfig.Antennae = { Angle = 12, Lag = 1.2 }
BeeAnimationConfig.Limbs = { Angle = 10, Lag = 0.9 } -- arms and legs dangle

return BeeAnimationConfig
