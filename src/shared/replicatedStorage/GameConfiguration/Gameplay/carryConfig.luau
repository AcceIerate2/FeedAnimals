--[[
	Carrying boss eggs home (CarryService). Picking up a boss egg doesn't put it in your inventory straight away:
	you carry it in both arms in front of you, and only once you're out of the zones (off every zone's Ground) do
	your carried eggs go into your egg inventory, with the last one you picked up equipped in your hand.
	There is no limit to how many you can carry: eggs left lying around vanish after a while, so grab fast.
]]
local CarryConfig = {}

CarryConfig.PickupTime = 2 -- seconds to hold the Pick Up prompt on a boss egg
CarryConfig.PickupPromptTag = "EggPickupPrompt" -- on those prompts, so a Fast Pick owner's screen shortens their hold
-- While carrying, your hands are full: every tool is put away and none can be equipped until the eggs are home or
-- dropped (CarryService on the server, CarryController on your screen).
CarryConfig.HandsFull = true

-- Die while carrying: the eggs fall out where you died (anyone can grab them) if that's inside a zone, otherwise
-- they're gone. They last this long on the ground.
CarryConfig.DropOnDeath = true
CarryConfig.DroppedLifetime = 10
-- The Drop Egg button (StarterGui.Hud.DropEgg, shown while carrying): drops the most recently picked-up egg first,
-- one per press, directly on the ground at their position, with no flight (gone after DroppedLifetime).
CarryConfig.DropButton = {
	Cooldown = 0.25, -- seconds between drops
	-- Where it sits: centred, Gap pixels over the hotbar (and the open inventory), or Margin pixels up from the bottom
	-- if there is none showing; never smaller than MinSize pixels (so it is easy to tap on a phone).
	Gap = 12,
	Margin = 16,
	MinSize = Vector2.new(140, 48),
}

CarryConfig.CheckInterval = 0.2 -- seconds between checks for whether carriers have left the zones

-- The eggs in their arms: each its real size (by its weight, eggsConfig.ShownSize, as it lay on the ground), the
-- first against their chest and any more piled on top of it.
CarryConfig.Stack = {
	Scale = 1, -- share of the egg's real size
	Forward = 0.25, -- studs between the front of their torso and the egg
	Bottom = 0.1, -- studs above the bottom of their torso the first egg's bottom sits
	Gap = 0.05, -- studs between eggs in the pile
}

-- Running fast with an egg or animal (in your arms or in your hand), your torso locks straight and the arm holding
-- it stops swinging, so it glides instead of shaking; your legs keep running (SteadyHoldController, every screen).
CarryConfig.Steady = {
	From = 18, -- studs/s you start locking at (slower is Roblox's own animation, untouched)...
	Full = 28, -- ...fully locked from this fast
	BlendTime = 0.15, -- seconds to lock or let go
	HeldShoulder = 90, -- degrees the arm with the tool is held forward (where Roblox holds tools)
	Distance = 250, -- studs from your camera other players are steadied within
}

-- Both arms out in front, wrapped round the egg (CarryController, on every screen). Degrees.
CarryConfig.Arms = {
	Shoulder = 80, -- raised forward (90 = straight out)
	Inward = 22, -- turned in towards the egg
	Elbow = 18, -- bent round it
	BlendTime = 0.2, -- seconds to raise or lower them
}

return CarryConfig
