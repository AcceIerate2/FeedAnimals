local OfflineConfig = {}

--[[
	Offline earnings, like ClimbForAnimals: while a player is away their animals keep earning cash at Rate of
	their $/s (the animals out on their plot when they left; x2 Money counts, a timed x2 Cash boost doesn't), for at most MaxHours. When they come back it waits
	on the Welcome Back panel (StarterGui.Panels.OfflineEarnings, OfflineService / OfflineEarningsController):
	Okay! takes it, Double it! buys twice as much with Robux (DoubleProductId; 0 = not set up yet, says
	"coming soon"). Away for less than MinSeconds: nothing.
]]
OfflineConfig.Rate = 0.05 -- share of their $/s they earn a second while away (ClimbForAnimals: 10%; was too generous here)
OfflineConfig.MaxHours = 6 -- longer absences pay nothing extra (ClimbForAnimals: 10 hours). The most: Rate x MaxHours of online earning (18 min)
OfflineConfig.SeenInterval = 60 -- seconds between saves of "still here", so a server crash doesn't count their time online as away
OfflineConfig.MinSeconds = 60
OfflineConfig.DoubleProductId = 3734584042
OfflineConfig.DoubleDisplayPrice = 29 -- (the button shows Roblox's live price once there's a product)

-- The banner at the top of the screen (StarterGui.Hud.OfflineEarnings, made in Studio; OfflineBannerController):
-- "You earn $X/Day offline!", X being the most a full absence pays. It fades in while they stand on their own plot
-- and out when they step off (hidden during the tutorial, and while it would say $0).
OfflineConfig.Banner = {
	Text = "You earn {Cash}/Day offline! 😈",
	CashColor = "#59FF1F",
	FadeTime = 0.35, -- seconds to fade in or out
	CheckInterval = 0.25, -- seconds between checks of whether they are on their plot
	AboveFloor = 20, -- studs above the plot floor that still count as on it
}

-- When they open the Roblox menu (maybe to leave): a header at the top (StarterGui.MenuOfflineHeader.Header) reminding
-- them what they earn offline, popping in with a cha-ching; gone when the menu closes. Text: the Title's ({Cash} as in
-- Banner); the Subtitle's text is set in Studio. Sound: a path under SoundService.src.Sfx.
OfflineConfig.MenuHeader = {
	Text = "You earn {Cash}/Day offline! 😈",
	NoCashText = "Your animals earn cash while you're away! 😈", -- (before they earn any)
	Sound = "Cash/Register",
	PopFrom = 0.6, -- it pops in from this size...
	PopTime = 0.35, -- ...over this many seconds (springing past a little)
	HideTime = 0.15, -- seconds it takes to shrink away
}

-- Cash for being away this many seconds while earning cashPerSecond online.
function OfflineConfig.OfflineCash(cashPerSecond: number, seconds: number): number
	if seconds < OfflineConfig.MinSeconds or cashPerSecond <= 0 then
		return 0
	end
	return math.floor(cashPerSecond * OfflineConfig.Rate * math.min(seconds, OfflineConfig.MaxHours * 3600))
end

return OfflineConfig
