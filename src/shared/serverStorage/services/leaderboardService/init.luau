-- Roblox Services
local DataStoreService = game:GetService("DataStoreService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local leaderboardsConfig = require(ReplicatedStorage.src.GameConfiguration.General.leaderboardsConfig)

-- Helper Functions
local function budget(requestType: Enum.DataStoreRequestType): boolean
	local ok, left = pcall(DataStoreService.GetRequestBudgetForRequestType, DataStoreService, requestType)
	return ok and left > 0
end

local function formatScore(format: string, score: number): string
	if format == "CashPerSecond" then
		return `${NumberShortner(score)}/s`
	end
	return NumberShortner(score)
end

-->
-- The global leaderboards (leaderboardsConfig): saves each player's scores to OrderedDataStores now and then,
-- shares the top of each through MemoryStore (one server reads the data stores for everyone), and fills in
-- the boards in workspace.Leaderboards (their UI is made in Studio).
local LeaderboardService = knit.CreateService({
	Name = "LeaderboardService",
	Client = {},
	Config = leaderboardsConfig,
	Written = {}, -- [player]: { [board name]: the score last saved }
	NextWrite = {}, -- [player]: os.clock() of their next save
	Shown = {}, -- [board name]: the entries on it now (kept if an update fails)
})

-- Private Methods
-- Their score on this board right now, as a whole number (nil if there isn't one).
function LeaderboardService:score(player: Player, board): number?
	local value
	if board.Stat == "CashPerSecond" then
		value = self.AnimalService:GetCashPerSecond(player)
	elseif board.Stat == "MaxHealth" then
		-- Their max health: the Health upgrade level plus Health packs (the saved "Health" value is never updated).
		if self.DataService:GetProfile(player) then
			value = knit.GetService("StatUpgradeService"):GetMaxHealth(player)
		end
	elseif self.DataService:GetProfile(player) then
		value = self.DataService:GetValue(player, board.Stat)
	end
	if typeof(value) ~= "number" or value ~= value then
		return nil
	end
	return math.clamp(math.floor(value), 0, self.Config.MaxScore)
end

-- Saves their scores that changed since the last save (only while the server has budget for it).
function LeaderboardService:save(player: Player)
	if player.UserId <= 0 then
		return -- Studio test players
	end
	local written = self.Written[player] or {}
	self.Written[player] = written
	for name, board in self.Config.Boards do
		local score = self:score(player, board)
		if not score or score <= 0 or written[name] == score then
			continue
		end
		if not budget(Enum.DataStoreRequestType.SetIncrementSortedAsync) then
			return -- try again next time
		end
		local store = DataStoreService:GetOrderedDataStore(board.Store)
		-- Their best ever: a lower score never replaces a higher one already on the board.
		local ok, err = pcall(store.UpdateAsync, store, tostring(player.UserId), function(old)
			return math.max(if typeof(old) == "number" then old else 0, score)
		end)
		if ok then
			written[name] = score
		else
			warn(`[LeaderboardService] Couldn't save {player.Name}'s {name}: {err}`)
		end
	end
end

-- The board's top straight from its OrderedDataStore, with names (one batch lookup): { { UserId, Name, Score } }.
function LeaderboardService:readStore(board)
	if not budget(Enum.DataStoreRequestType.GetSortedAsync) then
		return nil
	end
	local store = DataStoreService:GetOrderedDataStore(board.Store)
	local ok, pages = pcall(store.GetSortedAsync, store, false, self.Config.Top)
	if not ok then
		warn(`[LeaderboardService] Couldn't read {board.Store}: {pages}`)
		return nil
	end
	local entries, ids = {}, {}
	for _, item in pages:GetCurrentPage() do
		local userId = tonumber(item.key)
		if userId then
			table.insert(entries, { UserId = userId, Score = item.value })
			table.insert(ids, userId)
		end
	end
	local names = {}
	if #ids > 0 then
		local found, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, ids)
		for _, info in if found then infos else {} do
			names[info.Id] = info.DisplayName or info.Username
		end
	end
	for _, entry in entries do
		entry.Name = names[entry.UserId] or "Player"
	end
	return entries
end

-- The board's top: from the shared MemoryStore copy while it's fresh; otherwise the one server that takes the
-- lock reads the data store and shares it. Others carry on showing what they had until it's shared.
function LeaderboardService:fetch(name: string, board)
	local map = self.Map
	local key = board.Store
	local refresh = self.Config.RefreshInterval
	local cached
	if map then
		local ok, value = pcall(map.GetAsync, map, key)
		cached = ok and value or nil
		if cached and os.time() - (cached.At or 0) < refresh then
			return cached.Entries
		end
		local locked, holder = pcall(map.UpdateAsync, map, key .. ":Lock", function(old)
			if old then
				return nil -- another server is updating it
			end
			return game.JobId
		end, refresh)
		if not (locked and holder == game.JobId) then
			return if cached then cached.Entries else self.Shown[name]
		end
	end

	local entries = self:readStore(board)
	if entries and map then
		pcall(map.SetAsync, map, key, { At = os.time(), Entries = entries }, refresh * 5)
	end
	return entries or (cached and cached.Entries) or self.Shown[name]
end

-- The List scrolls once there are more rows than fit: its canvas grows with the row count, all in Scale (no pixel
-- sizes), rows keeping the size they're made at in Studio (RowTemplate's height and the layout's gap are shares of
-- the List itself).
function LeaderboardService:fitCanvas(list: Instance, template: GuiObject, count: number)
	if not list:IsA("ScrollingFrame") then
		return
	end
	local layout = list:FindFirstChildWhichIsA("UIListLayout")
	local rowShare = template:GetAttribute("BaseHeight") or template.Size.Y.Scale
	template:SetAttribute("BaseHeight", rowShare)
	local gapShare = 0
	if layout then
		gapShare = layout:GetAttribute("BaseGap") or layout.Padding.Scale
		layout:SetAttribute("BaseGap", gapShare)
	end
	-- How tall the rows are together, in Lists.
	local content = math.max(count * rowShare + math.max(count - 1, 0) * gapShare, 1)
	-- (CanvasSize's Scale is a share of the List's parent; its children's, a share of the canvas.)
	list.CanvasSize = UDim2.fromScale(0, list.Size.Y.Scale * content)
	for _, row in list:GetChildren() do
		if row:IsA("GuiObject") and (row.Name == "Row" or row == template) then
			row.Size = UDim2.new(row.Size.X.Scale, row.Size.X.Offset, rowShare / content, 0)
		end
	end
	if layout then
		layout.Padding = UDim.new(gapShare / content, 0)
	end
end

-- Fills the board's rows from its RowTemplate.
function LeaderboardService:render(name: string, board, entries)
	local model = workspace:FindFirstChild("Leaderboards") and workspace.Leaderboards:FindFirstChild(name)
	local gui = model and model:FindFirstChild("Board", true)
	local background = gui and gui:FindFirstChild("Background")
	local list = background and background:FindFirstChild("List")
	local template = list and list:FindFirstChild("RowTemplate")
	if not template then
		return
	end
	self.Shown[name] = entries
	for _, row in list:GetChildren() do
		if row.Name == "Row" then
			row:Destroy()
		end
	end
	for rank, entry in entries or {} do
		local row = template:Clone()
		row.Name = "Row"
		row.LayoutOrder = rank
		row.Visible = true
		row.Rank.Text = `#{rank}`
		row.Rank.TextColor3 = self.Config.RankColors[rank] or Color3.new(1, 1, 1)
		row.Avatar.Image = `rbxthumb://type=AvatarHeadShot&id={entry.UserId}&w=150&h=150`
		row.PlayerName.Text = entry.Name
		row.Value.Text = formatScore(board.Format, entry.Score)
		row.Parent = list
	end
	self:fitCanvas(list, template, #(entries or {}))
	local empty = background:FindFirstChild("Empty")
	if empty then
		empty.Visible = not entries or #entries == 0
	end
end

function LeaderboardService:refresh()
	for name, board in self.Config.Boards do
		local entries = self:fetch(name, board)
		if entries then
			self:render(name, board, entries)
		end
	end
end

-- LifeCycle
function LeaderboardService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.AnimalService = knit.GetService("AnimalService")
	local ok, map = pcall(MemoryStoreService.GetHashMap, MemoryStoreService, self.Config.MemoryStoreName)
	self.Map = if ok then map else nil
end

function LeaderboardService:KnitStart()
	-- Each player's first save comes at a random point in their first interval, so saves spread out.
	local function added(player: Player)
		self.NextWrite[player] = os.clock() + math.random(15, self.Config.WriteInterval)
	end
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Players.PlayerAdded:Connect(added)
	Players.PlayerRemoving:Connect(function(player)
		self:save(player)
		self.Written[player] = nil
		self.NextWrite[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			self:save(player)
		end
	end)

	task.spawn(function()
		while true do
			local now = os.clock()
			for player, at in self.NextWrite do
				if now >= at and player.Parent == Players then
					self.NextWrite[player] = now + self.Config.WriteInterval
					task.spawn(self.save, self, player)
				end
			end
			task.wait(5)
		end
	end)

	task.spawn(function()
		for name, board in self.Config.Boards do
			self:render(name, board, {}) -- hides the sample row until the first update
		end
		while true do
			self:refresh()
			task.wait(self.Config.RefreshInterval + math.random() * 5) -- a little jitter, so servers spread out
		end
	end)
end

return LeaderboardService
