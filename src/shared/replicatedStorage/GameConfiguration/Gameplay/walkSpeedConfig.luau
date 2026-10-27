local WalkSpeedConfig = {}

--[[
	WalkSpeed = BaseWalkSpeed * the player's Speed upgrade multiplier (statUpgradeConfig).
	While Slow Mode (the HUD switch) is on, it's capped at SlowModeSpeed.
]]
WalkSpeedConfig.BaseWalkSpeed = 26 -- WalkSpeed at x1 Speed
WalkSpeedConfig.SlowModeSpeed = 20 -- WalkSpeed is capped at this while Slow Mode is on

return WalkSpeedConfig
