local TopbarHealthConfig = {}

--[[
	White "85.2K / 98.9K" text right under Roblox's own health bar in the top-right of the screen
	(TopbarHealthController). Roblox draws that bar itself, so the text is lined up with where it sits (measured in
	Play: 125px wide, 16px in from the right edge, its bottom 14px above the bottom of the top bar).
]]
TopbarHealthConfig.BarWidth = 125 -- pixels
TopbarHealthConfig.RightMargin = 16 -- pixels from the right edge of the screen
TopbarHealthConfig.BarBottomAboveInset = 14 -- pixels the bar's bottom sits above the bottom of the top bar
TopbarHealthConfig.Gap = 2 -- pixels between the bar and the text
TopbarHealthConfig.TextHeight = 18 -- pixels
TopbarHealthConfig.Outline = 1.5 -- black outline thickness
TopbarHealthConfig.ShowWhenFull = false -- Roblox only shows its bar once you're hurt; the text does the same

return TopbarHealthConfig
