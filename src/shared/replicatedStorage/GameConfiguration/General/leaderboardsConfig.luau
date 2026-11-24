local LeaderboardsConfig = {}

--[[
	The global leaderboards (all servers, all time): each player's best score is saved in an OrderedDataStore,
	and the top ones show on the boards in workspace.Leaderboards (made in Studio: <Board>.UiPart.Board, with
	a List holding a hidden RowTemplate of Rank, Avatar, PlayerName and Value, an Empty label and a Footer).

	Built to stay inside Roblox's limits at any player count (10k+ CCU):
	- Writes: each server saves only its own players, each at most once every WriteInterval seconds and only
	  when their score has changed (plus once when they leave). About 1 write per player per minute for both
	  boards together, well under the 60 + 10 per player per minute a server gets.
	- Reads: the top list is shared through MemoryStore. Every RefreshInterval, one server in the whole game
	  (whichever takes the lock first) reads the OrderedDataStores and looks the names up in one batch, and
	  puts the result in MemoryStore; every other server just reads that. So the data stores see about one read
	  per board per RefreshInterval for the entire game, however many servers there are.

	Boards: [name in workspace.Leaderboards] = { Store = the OrderedDataStore's name (change the version to
	start the board over), Stat = what's ranked ("CashPerSecond" or a number saved in player data like
	"Health"), Format = how a score shows }.
]]
LeaderboardsConfig.Boards = {
	CashPerSecond = { Store = "Leaderboard_CashPerSecond_v1", Stat = "CashPerSecond", Format = "CashPerSecond" },
	Health = { Store = "Leaderboard_Health_v1", Stat = "MaxHealth", Format = "Number" }, -- (MaxHealth: upgrades + Health packs)
}

LeaderboardsConfig.Top = 50 -- rows on each board (its List scrolls: about 10 show at once)
LeaderboardsConfig.WriteInterval = 120 -- seconds between saves of one player's score (only if it changed)
LeaderboardsConfig.RefreshInterval = 60 -- seconds between updates of the boards
LeaderboardsConfig.MemoryStoreName = "Leaderboards"
LeaderboardsConfig.RankColors = { -- the rank number of the top 3
	Color3.fromRGB(255, 215, 60),
	Color3.fromRGB(215, 220, 235),
	Color3.fromRGB(225, 150, 90),
}
LeaderboardsConfig.MaxScore = 2 ^ 53 -- scores are saved as whole numbers up to this

return LeaderboardsConfig
