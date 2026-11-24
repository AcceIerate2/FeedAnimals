local AfkConfig = {}

--[[
	Auto rejoin: Roblox kicks anyone idle for 20 minutes. Just before that, AfkController asks AfkService to teleport
	them back in (the same server if it has room, otherwise any), so an AFK player keeps playing instead of being
	kicked. Roblox's own Idled event (it fires about two minutes into being idle, then every 30 seconds after) says
	how long they've been idle.
]]
AfkConfig.Enabled = true
-- Idle seconds (as Idled reports them) before rejoining. Idled's count may or may not include its first two
-- minutes, so 17 minutes lands between 17 and 19 minutes idle: always before the 20 minute kick.
AfkConfig.RejoinAfter = 17 * 60
AfkConfig.RetryAfter = 20 -- seconds before trying again if the teleport failed

return AfkConfig
