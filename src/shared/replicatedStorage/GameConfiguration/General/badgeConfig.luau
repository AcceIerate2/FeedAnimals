local badgesConfig = {}

--[[
	Badge ids (BadgeService awards them; 0 = that badge isn't made yet, so it's skipped). Badges are made on the
	Creator Dashboard (or Open Cloud); paste each new id here.
]]

-- Given to everyone who joins.
badgesConfig.WelcomeBadges = {
	927549005527833, -- Welcome!
}

-- For helping defeat each zone's boss (zonesConfig zone name = its badge).
badgesConfig.Bosses = {
	Zone1 = 868638143675898, -- Bunny
	Zone2 = 1551672992834717, -- Bull
	Zone3 = 3718532548923290, -- Triple Cobra
	Zone4 = 2060958120422802, -- Lion
	Zone5 = 2887626587030751, -- Mammoth
	Zone6 = 1271456254414860, -- Unicorn
	Zone7 = 3059516631155047, -- T-Rex
	Zone8 = 3150357370650566, -- Shark
	Zone9 = 3392526213518238, -- Spinosaurus
}

badgesConfig.FirstHatch = 0 -- hatch your first egg (off: badge 2254304217459824 is disabled on Roblox)
badgesConfig.FullyFed = 0 -- feed an animal until it's full (off: badge 1187061712200907 is disabled on Roblox)

return badgesConfig
