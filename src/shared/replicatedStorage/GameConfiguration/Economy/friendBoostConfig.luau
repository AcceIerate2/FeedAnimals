local FriendBoostConfig = {}

--[[
	Friend Boost: every Roblox friend in the same server adds PerFriend to their animals' cash (up to Max), shown
	beside the health bar as the friends icon and their bonus (StarterGui.Hud.FriendBoost: "+20%",
	FriendBoostController). Tapping it opens Roblox's invite-friends menu. The server works it out (FriendBoostService) as players come and go.
	It doesn't count toward offline earnings (they're not there with them).
]]
FriendBoostConfig.PerFriend = 0.1 -- +10% per friend in the server
FriendBoostConfig.Max = 0.5 -- at most +50%
FriendBoostConfig.Text = "+%d%%" -- %d: the bonus in percent ("+0%", "+20%")

-- Their cash multiplier from this many friends being here.
function FriendBoostConfig.Multiplier(friends: number): number
	return 1 + math.min(friends * FriendBoostConfig.PerFriend, FriendBoostConfig.Max)
end

return FriendBoostConfig
