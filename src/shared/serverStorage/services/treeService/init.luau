-- Roblox Services
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local ServerStorage = game:GetService("ServerStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)

-- Config
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)

-- Helper Functions
local failed = notificationConfig.Failed
local succeeded = notificationConfig.Succeeded

-- Anchored, walk-through decoration (nothing on it gets in the way or is touched).
local function setDecor(model: Instance)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end
	end
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

-- Stands whoever's on this seat back up.
local function eject(seat: Seat)
	local occupant = seat.Occupant
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	if occupant then
		occupant.Sit = false
	end
end

-->
-- Each plot owner's fruit tree (treesConfig), on their plot's TreeSpot, with its chair facing it. It only gives fruit
-- while they water it: sitting on the chair pays its Amount of Fruits every second straight into their Fruits (no
-- limit), and their Watering attribute tells every screen to play the watering (WateringController). While they're
-- away it keeps paying at the offline rate, saved for them to claim when they come back (the Welcome Back panel,
-- OfflineFruitsController). Feeding an animal (FeedingService) spends them. Upgrading swaps the tree and its chair.
-- Its upgrade sign is the plot's TreeUpgradeSign (TreeController fills it).
local TreeService = knit.CreateService({
	Name = "TreeService",
	Client = {
		Harvested = knit.CreateSignal(), -- (amount, boosted) to the waterer, each lot they get
		ShowBoost = knit.CreateSignal(), -- (token) to the waterer: pop up an x2 button
		BoostStarted = knit.CreateSignal(), -- (duration) to the waterer: their click counted
		Notify = knit.CreateSignal(), -- (notificationData): their tree grew from a Robux purchase
		FruitsRewarded = knit.CreateSignal(), -- (amount) to them when they claim Fruits as a reward, for its effect
	},
	Config = treesConfig,
	Trees = {}, -- [player]: { Plot, Model, Chair, Seat, Connections }
	Boosts = {}, -- [player]: { Elapsed, Token, Until } while they water
	OfflinePrepared = {}, -- [player]: true once their time away has been worked out this session
})

-- Client Exposed Methods
function TreeService.Client:Upgrade(player: Player)
	return self.Server:Upgrade(player)
end

function TreeService.Client:StopWatering(player: Player)
	return self.Server:StopWatering(player)
end

function TreeService.Client:ClaimOffline(player: Player)
	return self.Server:ClaimOffline(player)
end

function TreeService.Client:ClaimBoost(player: Player, token: string)
	return self.Server:ClaimBoost(player, token)
end

-- Public Methods
function TreeService:GetLevel(player: Player): number
	local level = self.DataService:GetValue(player, "TreeLevel")
	return math.clamp(if typeof(level) == "number" then level else 1, 1, self.Config.MaxLevel)
end

function TreeService:Upgrade(player: Player)
	local tree = self.Trees[player]
	if not tree then
		return { Status = false }
	end
	local nextLevel = self:GetLevel(player) + 1
	if nextLevel > self.Config.MaxLevel then
		return failed(`Tree {notificationConfig.Highlight("Maxed")}!`)
	end
	-- Free on its tutorial step (tutorialConfig).
	local cost = if self.TutorialService:IsFree(player, "Tree") then 0 else self.Config.Levels[nextLevel].Cost
	if not self.CashService:CanAfford(player, cost) then
		return failed(`Need {notificationConfig.Cash(cost, "Bad")}!`)
	end
	self.CashService:ManipulatePlayerCash(player, -cost, "Addition")
	self:setLevel(player, nextLevel)
	return self:upgraded(nextLevel)
end

-- What they're told when their tree reaches this level, bought with cash or Robux.
function TreeService:upgraded(level: number)
	local data = self.Config.Levels[level]
	return succeeded(
		`Tree {notificationConfig.Good("Upgraded")}! {notificationConfig.Good(`+{NumberShortner(data.Amount)} {self.Config.Currency.Name}/s`)}`,
		"Generic",
		{ Layer = SoundService.src.Sfx.Upgrade.Tree }
	)
end

-- How many Fruits they have. Saves from before Fruits was one currency kept a count per fruit: those are added up.
function TreeService:GetFruits(player: Player): number
	local saved = self.DataService:GetValue(player, "Fruits")
	if typeof(saved) == "number" then
		return saved
	end
	local total = 0
	if typeof(saved) == "table" then
		for _, count in saved do
			if typeof(count) == "number" then
				total += count
			end
		end
	end
	self.DataService:GetValueObject(player, "Fruits"):Set(total)
	return total
end

function TreeService:AddFruits(player: Player, amount: number)
	if amount > 0 then
		self.DataService:GetValueObject(player, "Fruits"):Set(self:GetFruits(player) + amount)
	end
end

-- Fruits they claimed as a reward (offline earnings, index rewards): added, with the big reward effect on their
-- screen (TreeController), like collecting cash.
function TreeService:RewardFruits(player: Player, amount: number)
	if amount > 0 then
		self:AddFruits(player, amount)
		self.Client.FruitsRewarded:Fire(player, amount)
	end
end

-- Whether they're sitting on their own tree's chair.
function TreeService:IsWatering(player: Player): boolean
	local tree = self.Trees[player]
	local humanoid = humanoidOf(player)
	return tree ~= nil and tree.Seat ~= nil and humanoid ~= nil and tree.Seat.Occupant == humanoid
end

-- The STOP button: off the chair (their screen then steps them beside it).
function TreeService:StopWatering(player: Player)
	local tree = self.Trees[player]
	if tree and tree.Seat and self:IsWatering(player) then
		eject(tree.Seat)
	end
	return true
end

-- Clicked the x2 button they were shown: what they get is multiplied for a while.
function TreeService:ClaimBoost(player: Player, token: string)
	local boost = self.Boosts[player]
	if not boost or typeof(token) ~= "string" or boost.Token ~= token or not self:IsWatering(player) then
		return false
	end
	local duration = self.Config.Boost.Duration
	boost.Token = nil
	boost.Elapsed = 0
	boost.Until = os.clock() + duration
	-- Every screen shows it (WateringController): when it ends, in server time.
	player:SetAttribute("WateringBoostUntil", workspace:GetServerTimeNow() + duration)
	self.Client.BoostStarted:Fire(player, duration)
	return true
end

-- Okay! on the Welcome Back panel: what they earned while away, into their Fruits.
function TreeService:ClaimOffline(player: Player)
	if not self.OfflinePrepared[player] then
		return { Status = false, Reason = "Your offline Fruits are still loading." }
	end
	local pending = self.DataService:GetValueObject(player, "PendingOfflineFruits")
	local amount = pending:Get() or 0
	if amount <= 0 then
		return { Status = false, Reason = "No offline Fruits to claim." }
	end
	pending:Set(0)
	self:RewardFruits(player, amount)
	return { Status = true, Amount = amount }
end

-- Private Methods
function TreeService:setLevel(player: Player, level: number)
	self.DataService:GetValueObject(player, "TreeLevel"):Set(level)
	local tree = self.Trees[player]
	if tree then
		self:buildTree(player, tree.Plot)
	end
end

-- Where the tree stands: on the ground under the plot's TreeSpot, turned the way it is.
function TreeService:placement(plot: Model): CFrame?
	local spot = plot:FindFirstChild(self.Config.Spot)
	if not spot or not spot:IsA("BasePart") then
		return nil
	end
	local ground = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	return CFrame.new(ground) * spot.CFrame.Rotation
end

-- Where its chair stands (on the ground), facing the tree: the plot's ChairSpot if it has one, otherwise out past
-- the tree, away from the plot's gate.
function TreeService:chairPlacement(plot: Model, treeCFrame: CFrame, treeSize: Vector3, chairSize: Vector3): CFrame
	local settings = self.Config.Chair
	local treeAt = treeCFrame.Position
	local at
	local spot = plot:FindFirstChild(settings.Spot)
	if spot and spot:IsA("BasePart") then
		at = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	else
		local out = PlotArea.GateDirection(plot) or treeCFrame.LookVector
		local reach = math.max(treeSize.X, treeSize.Z) / 2 + settings.Gap + chairSize.Z / 2
		at = treeAt + out * reach
	end
	return CFrame.lookAt(at, Vector3.new(treeAt.X, at.Y, treeAt.Z))
end

-- Their level's chair (a Model with a Seat; its front faces -Z) put down facing the tree. Only they can sit on it.
function TreeService:addChair(player: Player, tree, treeCFrame: CFrame, treeSize: Vector3)
	local data = self.Config.GetLevel(self:GetLevel(player))
	local folder = ServerStorage:FindFirstChild("Assets") and ServerStorage.Assets:FindFirstChild(self.Config.Chair.Folder)
	local template = folder and folder:FindFirstChild(data.Chair)
	if not template then
		warn(`[TreeService] Missing ServerStorage.Assets.{self.Config.Chair.Folder}.{data.Chair}`)
		return
	end
	local chair = template:Clone()
	chair.Name = "TreeChair"
	setDecor(chair)
	local seat = chair:FindFirstChildWhichIsA("Seat", true)
	if not seat then
		warn(`[TreeService] {data.Chair} has no Seat in it`)
		chair:Destroy()
		return
	end
	seat.CanTouch = true
	seat.Disabled = false
	local scale = self.Config.Chair.Scale or 1
	if scale ~= 1 then
		chair:ScaleTo(chair:GetScale() * scale)
	end

	-- Stood on the ground (its lowest point), centred where it goes.
	local _, size = chair:GetBoundingBox()
	local placement = self:chairPlacement(tree.Plot, treeCFrame, treeSize, size)
	chair:PivotTo(placement)
	local box, boxSize = chair:GetBoundingBox()
	local bottom = box.Position - Vector3.new(0, boxSize.Y / 2, 0)
	chair:PivotTo(chair:GetPivot() + (placement.Position - bottom))
	chair:SetAttribute("OwnerUserId", player.UserId)
	chair.Parent = tree.Plot

	tree.Chair = chair
	tree.Seat = seat
	table.insert(
		tree.Connections,
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local occupant = seat.Occupant
			local sitter = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
			if occupant and sitter ~= player then
				eject(seat)
				return
			end
			player:SetAttribute("Watering", if occupant then true else nil)
		end)
	)
end

function TreeService:clear(tree)
	for _, connection in tree.Connections or {} do
		connection:Disconnect()
	end
	tree.Connections = {}
	for _, key in { "Model", "Chair" } do
		if tree[key] then
			tree[key]:Destroy()
			tree[key] = nil
		end
	end
	tree.Seat = nil
end

-- Over the tree: its name and how many it gives a second while it's watered.
function TreeService:makeLabel(model: Model, level: number)
	local look = self.Config.Label
	local spot = model:FindFirstChild("Label", true)
	local gui = Instance.new("BillboardGui")
	gui.Name = "FruitLabel"
	gui.Size = look.Size
	gui.StudsOffsetWorldSpace = Vector3.new(0, look.Height, 0)
	gui.MaxDistance = look.MaxDistance
	gui.LightInfluence = 0
	if spot and spot:IsA("Attachment") then
		gui.Adornee = spot
	else
		gui.Adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		gui.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y + look.Height, 0)
	end
	local lines = {
		{ Name = "TreeName", Text = self.Config.GetLevel(level).Name, Color = look.NameColor },
		{ Name = "Rate", Text = self.Config.RateText(level), Color = look.RateColor },
	}
	for index, line in lines do
		local label = Instance.new("TextLabel")
		label.Name = line.Name
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, (index - 1) / #lines)
		label.Size = UDim2.fromScale(1, 1 / #lines)
		label.FontFace = look.Font
		label.TextScaled = true
		label.RichText = true
		label.TextColor3 = line.Color
		label.Text = line.Text
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Parent = label
		label.Parent = gui
	end
	gui.Parent = model
end

-- Its fruit on every one of its FruitSpots (just for show).
function TreeService:hangFruit(model: Model, fruit: string)
	local look = self.Config.FruitLooks[fruit]
	local template = look and self.Assets.Fruits:FindFirstChild(look.Model)
	if not template then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Fruit"
	for _, spot in model:GetDescendants() do
		if spot:IsA("Attachment") and spot.Name == "FruitSpot" then
			local piece = template:Clone()
			setDecor(piece)
			if piece:IsA("Model") then
				piece:PivotTo(spot.WorldCFrame)
			else
				piece.CFrame = spot.WorldCFrame
			end
			piece.Parent = folder
		end
	end
	folder.Parent = model
end

-- The tree and chair for their level (replacing the old ones). Sat on the old chair, they're sat on the new one.
function TreeService:buildTree(player: Player, plot: Model)
	local tree = self.Trees[player] or {}
	local wasWatering = self.Trees[player] ~= nil and self:IsWatering(player)
	self:clear(tree)
	self.Trees[player] = tree
	tree.Plot = plot

	local level = self:GetLevel(player)
	local data = self.Config.GetLevel(level)
	local template = self.Assets.Trees:FindFirstChild(data.Model)
	local treeCFrame = self:placement(plot)
	if not template or not treeCFrame then
		warn(`[TreeService] Missing Assets.Trees.{data.Model}, or the {self.Config.Spot} part in {plot:GetFullName()}`)
		return
	end

	-- Its pivot is on the ground at the bottom of its trunk.
	local model = template:Clone()
	model.Name = "FruitTree"
	setDecor(model)
	model:PivotTo(treeCFrame)
	model:SetAttribute("TreeLevel", level)
	self:makeLabel(model, level)
	self:hangFruit(model, data.Fruit)
	model.Parent = plot
	tree.Model = model

	self:addChair(player, tree, treeCFrame, model:GetExtentsSize())
	plot:SetAttribute("TreeLevel", level)
	self:GetFruits(player) -- turns an old per-fruit save into the one Fruits number

	local humanoid = humanoidOf(player)
	if wasWatering and tree.Seat and humanoid then
		tree.Seat:Sit(humanoid)
	end
end

-- Once a session, when they join: what they earned while they were away (since their last session ended) is put
-- aside to claim. Fruit left on the tree from before it stopped storing them goes into their Fruits.
function TreeService:prepareOffline(player: Player)
	if self.OfflinePrepared[player] then
		return
	end
	self.OfflinePrepared[player] = true

	local profile = self.DataService:GetProfile(player)
	local leftOnTree = profile and profile.TreeFruit
	if leftOnTree and (leftOnTree:Get() or 0) > 0 then
		self:AddFruits(player, leftOnTree:Get())
		leftOnTree:Set(0)
	end

	local lastSeen = self.DataService:GetValue(player, "LastSeen") or 0
	if not self.DataService:GetValue(player, "JoinedBefore") or lastSeen <= 0 then
		return
	end
	local seconds = math.max(os.time() - lastSeen, 0)
	local reward = self.Config.OfflineFruits(self:GetLevel(player), seconds)
	if reward > 0 then
		self.DataService:GetValueObject(player, "LastOfflineSeconds"):Set(seconds)
		local pending = self.DataService:GetValueObject(player, "PendingOfflineFruits")
		pending:Set((pending:Get() or 0) + reward)
	end
end

function TreeService:unloadPlot(player: Player, plot: Model)
	local tree = self.Trees[player]
	if tree then
		self:clear(tree)
	end
	self.Trees[player] = nil
	player:SetAttribute("Watering", nil)
	plot:SetAttribute("TreeLevel", nil)
end

-- Runs every Chair.Tick (deltaTime: seconds since the last run). Everyone sitting on their own chair gets their tree's
-- next lot each time its Interval is up (better trees pay out more often): Amount a second's worth, more while their
-- x2 is on, with any fraction carried over so the rate comes out exact. Also pops up their next x2 button when due.
function TreeService:payWaterers(deltaTime: number)
	local settings = self.Config.Boost
	local now = os.clock()
	for player in self.Trees do
		if player.Parent ~= Players or not self.DataService:GetProfile(player) or not self:IsWatering(player) then
			self.Boosts[player] = nil
			player:SetAttribute("WateringBoostUntil", nil)
			continue
		end
		local boost = self.Boosts[player]
		if not boost then
			boost = { Elapsed = 0, Until = 0, Timer = 0, Carry = 0 }
			self.Boosts[player] = boost
		end

		-- One button at a time: it stays up until clicked, and the next comes Interval seconds after that.
		if not boost.Token and now >= boost.Until then
			boost.Elapsed += deltaTime
			if boost.Elapsed >= settings.Interval then
				boost.Elapsed = 0
				boost.Token = HttpService:GenerateGUID(false)
				self.Client.ShowBoost:Fire(player, boost.Token)
			end
		end

		local tree = self.Config.GetLevel(self:GetLevel(player))
		boost.Timer += deltaTime
		if boost.Timer >= tree.Interval then
			-- A slow server tick never pays out a backlog in one go.
			boost.Timer = math.min(boost.Timer - tree.Interval, tree.Interval)
			local multiplier = if now < boost.Until then settings.Multiplier else 1
			local exact = tree.Amount * tree.Interval * multiplier + boost.Carry
			local amount = math.floor(exact)
			boost.Carry = exact - amount
			if amount > 0 then
				self:AddFruits(player, amount)
				self.Client.Harvested:Fire(player, amount, multiplier > 1)
			end
		end
	end
	for player in self.Boosts do
		if not self.Trees[player] then
			self.Boosts[player] = nil
		end
	end
end

-- Each level's Robux product buys exactly that level, so it only applies as the very next one. Double it! on the
-- Welcome Back panel gives them twice what they earned while away.
function TreeService:registerProducts()
	for level, data in self.Config.Levels do
		if not data.ProductId or data.ProductId == 0 then
			continue
		end
		self.MonetizationService.ProductIds[data.ProductId] = function(player: Player)
			if not self.Trees[player] or self:GetLevel(player) + 1 ~= level then
				error("Tree level no longer matches this product") -- leaves the receipt unprocessed
			end
			self:setLevel(player, level)
			self.Client.Notify:Fire(player, self:upgraded(level).NotificationData)
			return true
		end
	end
	local doubleId = self.Config.Offline.DoubleProductId
	if doubleId and doubleId ~= 0 then
		self.MonetizationService.ProductIds[doubleId] = function(player: Player)
			local pending = self.DataService:GetValueObject(player, "PendingOfflineFruits")
			local amount = pending:Get() or 0
			if amount <= 0 then
				error("No offline Fruits to double") -- leaves the receipt unprocessed
			end
			pending:Set(0)
			self:RewardFruits(player, amount * 2)
			return true
		end
	end
end

-- The top of their HUD Fruits bar is the most Fruits they've ever held: raised, and saved, as they reach a new record.
function TreeService:raiseBarGoal(player: Player)
	local saved = self.DataService:GetValue(player, "FruitBarGoal")
	local goal = self.Config.BarGoal(self:GetFruits(player), saved)
	if goal ~= saved then
		self.DataService:GetValueObject(player, "FruitBarGoal"):Set(goal)
	end
end

function TreeService:watchBarGoal(player: Player)
	if player:GetAttribute("WatchingBarGoal") then
		return
	end
	player:SetAttribute("WatchingBarGoal", true)
	self:raiseBarGoal(player)
	self.DataService:GetValueObject(player, "Fruits").Changed:Connect(function()
		self:raiseBarGoal(player)
	end)
end

-- LifeCycle
function TreeService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.PlotService = knit.GetService("PlotService")
	self.MonetizationService = knit.GetService("MonetizationService")
	self.TutorialService = knit.GetService("TutorialService")
	self.Assets = ReplicatedStorage:WaitForChild("Assets")
	self:registerProducts()

	self.PlotService.PlotLoaded:Connect(function(player: Player, plot: Model)
		self:prepareOffline(player)
		self:buildTree(player, plot)
		self:watchBarGoal(player)
	end)
	self.PlotService.PlotUnloaded:Connect(function(player: Player, plot: Model)
		self:unloadPlot(player, plot)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self.OfflinePrepared[player] = nil
	end)
end

function TreeService:KnitStart()
	task.spawn(function()
		while true do
			self:payWaterers(task.wait(self.Config.Chair.Tick))
		end
	end)
end

return TreeService
