local WalkSpeedConfig = {}

--[[
	WalkSpeed comes from the player's Speed level (statUpgradeConfig.Stats.Speed: 16, then +4 a level).
	While Slow Mode (the HUD switch) is on, it's capped at SlowModeSpeed.
]]
WalkSpeedConfig.SlowModeSpeed = 20 -- WalkSpeed is capped at this while Slow Mode is on

return WalkSpeedConfig
