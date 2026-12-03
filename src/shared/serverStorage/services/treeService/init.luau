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
local tutorialConfig = require(ReplicatedStorage.src.GameConfiguration.General.tutorialConfig)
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
-- limit), and their Watering attribute tells every screen to play the watering (WateringController). (Offline
-- earnings are cash now: OfflineService.) Feeding an animal (FeedingService) spends them. Upgrading swaps the tree and its chair.
-- Its upgrade sign is the plot's TreeUpgradeSign (TreeController fills it).
local TreeService = knit.CreateService({
	Name = "TreeService",
	Client = {
		Harvested = knit.CreateSignal(), -- (amount, boosted, event) to the waterer, each lot they get
		ShowBoost = knit.CreateSignal(), -- (token) to the waterer: pop up an x2 button
		BoostStarted = knit.CreateSignal(), -- (duration) to the waterer: their click counted
		Notify = knit.CreateSignal(), -- (notificationData): their tree grew from a Robux purchase
		FruitsRewarded = knit.CreateSignal(), -- (amount) to them when they claim Fruits as a reward, for its effect
	},
	Config = treesConfig,
	Trees = {}, -- [player]: { Plot, Model, Chair, Seat, Connections }
	Boosts = {}, -- [player]: { Elapsed, Token, Until } while they water
	Prepared = {}, -- [player]: true once their old saved fruit has been handed over this session
})

-- Client Exposed Methods
function TreeService.Client:Upgrade(player: Player)
	return self.Server:Upgrade(player)
end

function TreeService.Client:Sit(player: Player)
	return self.Server:Sit(player)
end

function TreeService.Client:StopWatering(player: Player)
	return self.Server:StopWatering(player)
end

function TreeService.Client:ClaimBoost(player: Player, token: string)
	return self.Server:ClaimBoost(player, token)
end

-- Public Methods
function TreeService:GetLevel(player: Player): number
	local level = self.DataService:GetValue(player, "TreeLevel")
	return math.clamp(if typeof(level) == "number" then level else 0, 0, self.Config.MaxLevel) -- 0: no tree yet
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
	local cost = if self.TutorialService:IsFree(player, "Tree") then tutorialConfig.Price else self.Config.Levels[nextLevel].Cost
	if not self.CashService:CanAfford(player, cost) then
		return failed(`Need {notificationConfig.Cash(cost, "Bad")}!`)
	end
	self.CashService:ManipulatePlayerCash(player, -cost, "Addition", nil, nil, { Type = "Shop", Sku = "Tree Upgrade", Detail = `Level - {nextLevel}` })
	self:setLevel(player, nextLevel)
	knit.GetService("MetricsService"):Upgraded(player, "Tree", nextLevel, "Cash")
	return self:upgraded(nextLevel)
end

-- What they're told when their tree reaches this level, bought with cash or Robux.
function TreeService:upgraded(level: number)
	local data = self.Config.Levels[level]
	if level == 1 then
		return succeeded(
			`Tree {notificationConfig.Good("Unlocked")}! {notificationConfig.Good(`+{NumberShortner(data.Amount)} {self.Config.Currency.Name}/s`)}`,
			"Generic",
			{ Layer = SoundService.src.Sfx.Upgrade.Tree }
		)
	end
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

-- reason: what they were for, for the Economy dashboard (CashService's Reason); without one it isn't logged.
function TreeService:AddFruits(player: Player, amount: number, reason: { Type: string, Sku: string }?)
	if amount > 0 then
		local total = self:GetFruits(player) + amount
		self.DataService:GetValueObject(player, "Fruits"):Set(total)
		if reason then
			knit.GetService("MetricsService"):Economy(player, "Fruits", amount, total, reason.Type, reason.Sku)
		end
	end
end

-- Fruits they claimed as a reward (index rewards): added, with the big reward effect on their
-- screen (TreeController), like collecting cash.
function TreeService:RewardFruits(player: Player, amount: number, reason: { Type: string, Sku: string }?)
	if amount > 0 then
		self:AddFruits(player, amount, reason)
		self.Client.FruitsRewarded:Fire(player, amount)
	end
end

-- Whether they're sitting on their own tree's chair.
-- The chair's prompt: sits them on their own tree's seat (only theirs, only if they're near it and free to sit).
function TreeService:Sit(player: Player): boolean
	local tree = self.Trees[player]
	local seat = tree and tree.Seat
	local humanoid = humanoidOf(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not seat or not seat.Parent or not humanoid or humanoid.Health <= 0 or not root or seat.Occupant then
		return false
	end
	if (root.Position - seat.Position).Magnitude > self.Config.Chair.SitPrompt.Distance + 6 then
		return false
	end
	seat:Sit(humanoid)
	return true
end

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
	self:placeSeat(player, tree, chair, seat)
	chair.Parent = tree.Plot
	tree.Chair = chair
end

-- The seat you actually sit on is ONE invisible seat per plot that stays for the whole session: each chair's own
-- seat is just for looks (switched off). Upgrading swaps the chair's look and slides this seat to the new chair's
-- sitting spot, carrying you with it, so you never get thrown off or stop watering. It's always level (a seat sits
-- you along its own axes, and the stump stool's is a cylinder on its side, which laid you on your side).
function TreeService:placeSeat(player: Player, tree, chair: Model, chairSeat: Seat)
	-- Where the chair's seat is, as a level slab on top of it facing the way the chair does.
	local r = chairSeat.CFrame
	local size = chairSeat.Size
	local function across(axis: Vector3): number
		return math.abs(r.RightVector:Dot(axis)) * size.X + math.abs(r.UpVector:Dot(axis)) * size.Y + math.abs(r.LookVector:Dot(axis)) * size.Z
	end
	local width, height, depth = across(Vector3.xAxis), across(Vector3.yAxis), across(Vector3.zAxis)
	local thickness = 0.2
	local _, yaw = chair:GetPivot():ToOrientation()
	local cframe = CFrame.new(chairSeat.Position + Vector3.new(0, height / 2 - thickness / 2, 0)) * CFrame.Angles(0, yaw, 0)
	chairSeat.Disabled = true
	chairSeat.CanTouch = false

	local seat = tree.Seat
	if not seat or not seat.Parent then
		seat = Instance.new("Seat")
		seat.Name = "TreeSeat"
		seat.Transparency = 1
		seat.Anchored = true
		seat.CanCollide = false
		seat.CanTouch = true
		seat:SetAttribute("OwnerUserId", player.UserId)
		tree.Seat = seat
		tree.SeatConnection = seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local occupant = seat.Occupant
			local sitter = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
			if occupant and sitter ~= player then
				eject(seat)
				return
			end
			player:SetAttribute("Watering", if occupant then true else nil)
		end)
	end
	seat.Size = Vector3.new(math.max(width, depth), thickness, math.max(width, depth))
	seat.CFrame = cframe -- anchored, so whoever's sat on it (welded to it) moves with it
	seat.Parent = tree.Plot
end

-- Takes away the tree and chair. The seat stays (with whoever's on it) unless the whole plot is going (all).
function TreeService:clear(tree, all: boolean?)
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
	if all then
		if tree.SeatConnection then
			tree.SeatConnection:Disconnect()
			tree.SeatConnection = nil
		end
		if tree.Seat then
			tree.Seat:Destroy()
			tree.Seat = nil
		end
	end
end

-- Over the tree: its name and how many it gives a second while it's watered.
function TreeService:makeLabel(model: Model, level: number)
	local look = self.Config.Label
	local spot = model:FindFirstChild("Label", true)
	local gui = Instance.new("BillboardGui")
	gui.Name = "FruitLabel"
	gui.Size = look.Size
	gui.StudsOffsetWorldSpace = Vector3.new(0, look.Height, 0)
	local forward = spot and spot:GetAttribute("TowardCamera")
	if typeof(forward) == "number" then
		gui.StudsOffset = Vector3.new(0, 0, forward)
	end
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
	local size = model:GetAttribute("FruitScale") or 1 -- bigger trees, bigger fruit
	for _, spot in model:GetDescendants() do
		if spot:IsA("Attachment") and spot.Name == "FruitSpot" then
			local piece = template:Clone()
			setDecor(piece)
			if piece:IsA("Model") then
				piece:ScaleTo(piece:GetScale() * size)
				piece:PivotTo(spot.WorldCFrame)
			else
				piece.Size *= size
				piece.CFrame = spot.WorldCFrame
			end
			piece.Parent = folder
		end
	end
	folder.Parent = model
end

-- The tree and chair for their level (replacing the old ones). Sat watering, they stay sat (placeSeat).
function TreeService:buildTree(player: Player, plot: Model)
	local tree = self.Trees[player] or {}
	self:clear(tree)
	self.Trees[player] = tree
	tree.Plot = plot

	local level = self:GetLevel(player)
	if level <= 0 then
		-- No tree yet: just the empty spot and its sign (the tutorial unlocks the first one).
		plot:SetAttribute("TreeLevel", 0)
		player:SetAttribute("TreeLevel", 0)
		return
	end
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

	self:addChair(player, tree, treeCFrame, model:GetAttribute("Footprint") or model:GetExtentsSize())
	plot:SetAttribute("TreeLevel", level)
	player:SetAttribute("TreeLevel", level) -- every screen styles their watering can by it (WateringController)
	self:GetFruits(player) -- turns an old per-fruit save into the one Fruits number
	-- Sat watering? The seat (and they on it) just slid to the new chair (placeSeat): they carry on watering.
end

-- Once a session, when they join: Fruits saved in older ways go into their Fruits (fruit left on the tree from
-- before it stopped storing them, and offline Fruits from before offline earnings became cash).
function TreeService:prepareSaved(player: Player)
	if self.Prepared[player] then
		return
	end
	self.Prepared[player] = true

	local profile = self.DataService:GetProfile(player)
	local leftOnTree = profile and profile.TreeFruit
	if leftOnTree and (leftOnTree:Get() or 0) > 0 then
		self:AddFruits(player, leftOnTree:Get())
		leftOnTree:Set(0)
	end

	local oldOffline = self.DataService:GetValueObject(player, "PendingOfflineFruits")
	if oldOffline and (oldOffline:Get() or 0) > 0 then
		self:AddFruits(player, oldOffline:Get())
		oldOffline:Set(0)
	end
end

function TreeService:unloadPlot(player: Player, plot: Model)
	local tree = self.Trees[player]
	if tree then
		self:clear(tree, true)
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
			-- Not in their chair: never left holding the can (a safety net if the chair's listener missed it).
			if player.Parent == Players and player:GetAttribute("Watering") then
				player:SetAttribute("Watering", nil)
			end
			continue
		end
		local boost = self.Boosts[player]
		if not boost then
			boost = { Elapsed = 0, Until = 0, Timer = 0, Carry = 0 }
			self.Boosts[player] = boost
			knit.GetService("MetricsService"):WateringStarted(player) -- sat down: their Watering funnel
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
			local boosted = (if now < boost.Until then settings.Multiplier else 1) * self:FruitBoostMultiplier(player)
			local events = knit.GetService("EventService")
			local eventMultiplier = events:Multiplier("Fruit") -- (a Fruit event)
			local multiplier = boosted * eventMultiplier
			local lot = tree.Amount * tree.Interval * multiplier
			local exact = lot + boost.Carry
			local amount = math.floor(exact)
			boost.Carry = exact - amount
			if amount > 0 then
				self:AddFruits(player, amount, { Type = "Gameplay", Sku = "Watering" })
				knit.GetService("MetricsService"):WateringEarned(player)
				-- (their own boost shows gold; an event's, its own look)
				self.Client.Harvested:Fire(player, amount, boosted > 1, if eventMultiplier > 1 then events:Current() else nil)
			end
		end
	end
	for player in self.Boosts do
		if not self.Trees[player] then
			self.Boosts[player] = nil
		end
	end
end

-- The x2 Fruit boost (Robux): the end times of its live stacks, soonest first (FruitBoostStacks, saved; an old
-- single boost, FruitBoostUntil, counts as one).
function TreeService:fruitBoostStacks(player: Player): { number }
	local now = os.time()
	local live = {}
	for _, ends in self.DataService:GetValue(player, "FruitBoostStacks") or {} do
		if typeof(ends) == "number" and ends > now then
			table.insert(live, ends)
		end
	end
	local old = self.DataService:GetValue(player, "FruitBoostUntil")
	if typeof(old) == "number" and old > now then
		table.insert(live, old)
	end
	table.sort(live)
	return live
end

-- The permanent Fruit Boost level they own (0 = none).
function TreeService:GetFruitBoostLevel(player: Player): number
	local level = self.DataService:GetValue(player, "FruitBoostLevel")
	return if typeof(level) == "number" then level else 0
end

-- Its multiplier now: their level's, times what's left of the old timed boost (each live stack adds
-- OldMultiplier - 1, up to OldMaxMultiplier).
function TreeService:FruitBoostMultiplier(player: Player): number
	local boost = self.Config.FruitBoost
	local multiplier = self.Config.FruitBoostMultiplier(self:GetFruitBoostLevel(player))
	local stacks = #self:fruitBoostStacks(player)
	if stacks > 0 then
		multiplier *= math.min(1 + stacks * (boost.OldMultiplier - 1), boost.OldMaxMultiplier)
	end
	return multiplier
end

-- Every screen can show it: FruitBoostMultiplier (nil while it's off), FruitBoostLevel, and FruitBoostUntil (when the
-- next old timed stack ends: unix time, like GetServerTimeNow; nil without one, so no timer shows).
function TreeService:showFruitBoost(player: Player)
	if not self.DataService:GetProfile(player) then
		return
	end
	local stacks = self:fruitBoostStacks(player)
	local multiplier = self:FruitBoostMultiplier(player)
	player:SetAttribute("FruitBoostUntil", stacks[1])
	player:SetAttribute("FruitBoostMultiplier", if multiplier > 1 then multiplier else nil)
	player:SetAttribute("FruitBoostLevel", self:GetFruitBoostLevel(player))
end

-- A Fruit Boost level bought (its product, or the Starter Pack's level 1). Returns false if they already own it or
-- better (nothing given; a purchase pays out instead). A higher level than the next (a stale prompt) is still given:
-- they paid for it.
function TreeService:SetFruitBoostLevel(player: Player, level: number): boolean
	local value = self.DataService:GetValueObject(player, "FruitBoostLevel")
	if not value then
		error("Profile not loaded") -- leaves the receipt unprocessed
	end
	if not self.Config.FruitBoost.Levels[level] or level <= self:GetFruitBoostLevel(player) then
		return false
	end
	value:Set(level)
	self:showFruitBoost(player)
	local multiplier = self.Config.FruitBoostMultiplier(level)
	self.Client.Notify:Fire(player, notificationConfig.Make(`{notificationConfig.Good(`x{multiplier} Fruits`)} Unlocked!`, "Accept"))
	return true
end

-- (old) One more stack of timed x2 Fruits lasting seconds: only a late receipt for the old product still gives one.
function TreeService:AddFruitBoost(player: Player, seconds: number)
	local value = self.DataService:GetValueObject(player, "FruitBoostStacks")
	if not value then
		error("Profile not loaded") -- leaves the receipt unprocessed
	end
	local live = self:fruitBoostStacks(player) -- (expired ones dropped; an old single boost becomes a stack)
	table.insert(live, os.time() + seconds)
	value:Update(function(saved)
		table.clear(saved)
		for _, ends in live do
			table.insert(saved, ends)
		end
	end)
	local old = self.DataService:GetValueObject(player, "FruitBoostUntil")
	if old then
		old:Set(0)
	end
	self:showFruitBoost(player)
	local multiplier = self:FruitBoostMultiplier(player)
	self.Client.Notify:Fire(player, notificationConfig.Make(`{notificationConfig.Good(`x{multiplier} Fruits`)} Activated!`, "Accept"))
end

-- Fruits a second their tree makes while watered (shop Fruits packs scale with it).
function TreeService:GetFruitsPerSecond(player: Player): number
	return self.Config.GetLevel(self:GetLevel(player)).Amount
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
	self.TutorialService = knit.GetService("TutorialService")
	self.Assets = ReplicatedStorage:WaitForChild("Assets")

	self.PlotService.PlotLoaded:Connect(function(player: Player, plot: Model)
		self:prepareSaved(player)
		self:showFruitBoost(player)
		self:buildTree(player, plot)
		self:watchBarGoal(player)
	end)
	self.PlotService.PlotUnloaded:Connect(function(player: Player, plot: Model)
		self:unloadPlot(player, plot)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self.Prepared[player] = nil
	end)
end

function TreeService:KnitStart()
	task.spawn(function()
		while true do
			self:payWaterers(task.wait(self.Config.Chair.Tick))
		end
	end)
	-- A stack of x2 Fruits running out drops the multiplier: every screen's told.
	task.spawn(function()
		while true do
			task.wait(1)
			local now = workspace:GetServerTimeNow()
			for _, player in Players:GetPlayers() do
				local untilTime = player:GetAttribute("FruitBoostUntil")
				if typeof(untilTime) == "number" and untilTime <= now then
					pcall(self.showFruitBoost, self, player)
				end
			end
		end
	end)
end

return TreeService
