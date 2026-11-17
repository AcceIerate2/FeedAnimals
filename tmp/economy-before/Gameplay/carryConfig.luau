--[[
	Carrying boss eggs home (CarryService). Picking up a boss egg doesn't put it in your inventory straight away:
	you carry it in both arms in front of you, and only once you're out of the zones (off every zone's Ground) do
	your carried eggs go into your egg inventory, with the last one you picked up equipped in your hand.
	How many you can carry at once is the Max Carry upgrade (statUpgradeConfig.Stats.MaxCarry).
]]
local CarryConfig = {}

CarryConfig.PickupTime = 0.65 -- seconds to hold the Pick Up prompt on a boss egg

-- Die while carrying: the eggs fall out where you died (anyone can grab them) if that's inside a zone, otherwise
-- they're gone. They last this long on the ground.
CarryConfig.DropOnDeath = true
CarryConfig.DroppedLifetime = 20

CarryConfig.CheckInterval = 0.2 -- seconds between checks for whether carriers have left the zones

-- The eggs in their arms: each its real size (by its weight, eggsConfig.ShownSize, as it lay on the ground), the
-- first against their chest and any more piled on top of it.
CarryConfig.Stack = {
	Scale = 1, -- share of the egg's real size
	Forward = 0.25, -- studs between the front of their torso and the egg
	Bottom = 0.1, -- studs above the bottom of their torso the first egg's bottom sits
	Gap = 0.05, -- studs between eggs in the pile
}

-- Both arms out in front, wrapped round the egg (CarryController, on every screen). Degrees.
CarryConfig.Arms = {
	Shoulder = 80, -- raised forward (90 = straight out)
	Inward = 22, -- turned in towards the egg
	Elbow = 18, -- bent round it
	BlendTime = 0.2, -- seconds to raise or lower them
}

return CarryConfig
