-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)

-- Helper Functions
local function failed(message: string)
	return {
		Status = false,
		NotificationData = {
			Message = message,
			Color = Color3.fromRGB(255, 0, 0),
			Sound = SoundService.src.Sfx.NotificationSounds.Decline,
		},
	}
end

local function succeeded(message: string)
	return {
		Status = true,
		NotificationData = {
			Message = message,
			Color = Color3.fromRGB(255, 255, 255),
			Sound = SoundService.src.Sfx.NotificationSounds.Accept,
		},
	}
end

-- "12 Fruits" in the currency's colour, for notifications.
local function fruitsText(amount: number): string
	local currency = treesConfig.Currency
	local color = currency.Color
	return `<font color="rgb({math.floor(color.R * 255)}, {math.floor(color.G * 255)}, {math.floor(color.B * 255)})">{NumberShortner(amount)} {currency.Name}</font>`
end

-- Anchored, walk-through decoration (nothing on it gets in the way or is touched; the tree's Hitbox is added after).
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

-->
-- Each plot owner's fruit tree (treesConfig), on their plot's TreeSpot: it grows its Amount of Fruits every second
-- (worked out from the time, so it keeps growing while they're away) up to its Capacity, showing them on its
-- branches with a count over it, and walking into it claims them into their Fruits (one currency). Feeding an
-- animal (FeedingService) spends them. Upgrading swaps the tree. Its upgrade sign is the plot's TreeUpgradeSign
-- (TreeController fills it).
local TreeService = knit.CreateService({
	Name = "TreeService",
	Client = {
		Harvested = knit.CreateSignal(), -- (amount) to the claimer (0 = they can't hold any more)
	},
	Config = treesConfig,
	Trees = {}, -- [player]: { Plot, Model, Touch (its Hitbox's Touched), Count (last shown) }
	LastCollect = {}, -- [player]: os.clock()
})

-- Client Exposed Methods
function TreeService.Client:Upgrade(player: Player)
	return self.Server:Upgrade(player)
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
		return failed("Your tree is already max level!")
	end
	local cost = self.Config.Levels[nextLevel].Cost
	if not self.CashService:CanAfford(player, cost) then
		return failed(`You need ${NumberShortner(cost)} to upgrade your tree!`)
	end
	self.CashService:ManipulatePlayerCash(player, -cost, "Addition")
	self:setLevel(player, nextLevel)
	local data = self.Config.Levels[nextLevel]
	return succeeded(`Your tree grew into a <font color="rgb(120, 235, 80)">{data.Name}</font>! It grows {fruitsText(data.Amount)} a second now.`)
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

-- Private Methods
-- What's on their tree now (and saves it when it's grown).
function TreeService:count(player: Player): number
	local stored = self.DataService:GetValue(player, "TreeFruit") or 0
	local updatedAt = self.DataService:GetValue(player, "TreeUpdatedAt") or 0
	local count, newUpdatedAt = self.Config.Filled(self:GetLevel(player), stored, updatedAt, workspace:GetServerTimeNow())
	if count ~= stored or newUpdatedAt ~= updatedAt then
		self.DataService:GetValueObject(player, "TreeFruit"):Set(count)
		self.DataService:GetValueObject(player, "TreeUpdatedAt"):Set(newUpdatedAt)
	end
	return count
end

-- Whether they're standing inside their tree's glowing ring (and not far above it).
function TreeService:inRing(player: Player): boolean
	local tree = self.Trees[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not tree or not tree.Model or not tree.Center or not root then
		return false
	end
	local offset = root.Position - tree.Center
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= tree.Radius
		and offset.Y >= -2
		and offset.Y <= self.Config.AutoCollect.Height
end

-- Claims what's on their tree into their Fruits (as much as they can hold; the rest stays on it). auto: from
-- standing in the ring, which says nothing when there's nothing to claim or they're full (walking in does).
function TreeService:collect(player: Player, auto: boolean?)
	local now = os.clock()
	if now - (self.LastCollect[player] or 0) < self.Config.CollectCooldown then
		return
	end
	self.LastCollect[player] = now
	local data = self.Config.GetLevel(self:GetLevel(player))
	local count = self:count(player)
	if count <= 0 then
		return
	end
	local held = self:GetFruits(player)
	local given = math.clamp(data.Capacity - held, 0, count)
	if given > 0 then
		self.DataService:GetValueObject(player, "Fruits"):Set(held + given)
		self.DataService:GetValueObject(player, "TreeFruit"):Set(count - given)
		if count >= data.Capacity then
			-- It was full (not growing): it starts again from now.
			self.DataService:GetValueObject(player, "TreeUpdatedAt"):Set(workspace:GetServerTimeNow())
		end
		self:showTree(player)
	end
	if given > 0 or not auto then
		self.Client.Harvested:Fire(player, given)
	end
end

function TreeService:setLevel(player: Player, level: number)
	-- What's grown so far counts at the old level's speed; it carries on at the new one.
	self:count(player)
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

function TreeService:clear(tree)
	if tree.Touch then
		tree.Touch:Disconnect()
		tree.Touch = nil
	end
	if tree.Model then
		tree.Model:Destroy()
		tree.Model = nil
	end
	tree.Count = nil
	tree.Center = nil
end

-- In the middle of the tree (on its Hitbox, the box round it all): how many Fruits are on it, on top of its leaves.
-- Its Count and Full attributes say how many; each screen draws and animates it (TreeController, by its tag).
function TreeService:makeCounter(hitbox: BasePart)
	local look = self.Config.Label
	local gui = Instance.new("BillboardGui")
	gui.Name = "FruitCounter"
	gui.Size = self.Config.Counter.Size
	gui.MaxDistance = self.Config.Counter.MaxDistance
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = hitbox
	gui.Enabled = false -- shown once there's fruit on it
	gui:SetAttribute("Count", 0)
	gui:AddTag(self.Config.Counter.Tag)
	-- The apple, then the number, side by side and centred.
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = gui
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Image = self.Config.Currency.Icon
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromScale(1, 1)
	icon.LayoutOrder = 1
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = icon
	icon.Parent = gui
	local label = Instance.new("TextLabel")
	label.Name = "Count"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.2, 1) -- as wide as its number (showTree)
	label.FontFace = look.Font
	label.TextScaled = true
	label.TextColor3 = look.CountColor
	label.Text = ""
	label.LayoutOrder = 2
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = hitbox
end

-- Over the tree: its name and how fast it grows them.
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

-- The tree for their level (replacing the old one), its label and its touch box.
function TreeService:buildTree(player: Player, plot: Model)
	local tree = self.Trees[player] or {}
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

	-- Walking into it anywhere claims: one invisible box round the whole tree.
	local boxCFrame, boxSize = model:GetBoundingBox()
	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Size = boxSize + Vector3.new(1, 0, 1)
	hitbox.CFrame = boxCFrame
	hitbox.Transparency = 1
	hitbox.Anchored = true
	hitbox.CanCollide = false
	hitbox.CanQuery = false
	hitbox.CanTouch = true
	hitbox.Parent = model
	tree.Touch = hitbox.Touched:Connect(function(hit: BasePart)
		local character = hit:FindFirstAncestorOfClass("Model")
		if character and Players:GetPlayerFromCharacter(character) == player then
			self:collect(player)
		end
	end)

	self:makeCounter(hitbox)

	-- The glowing ring round its base, like the stands have, sized to the tree: standing in it auto-claims.
	tree.Radius = self:addRing(model, treeCFrame, boxSize) or math.max(hitbox.Size.X, hitbox.Size.Z) / 2
	tree.Center = treeCFrame.Position

	model.Parent = plot
	tree.Model = model
	plot:SetAttribute("TreeLevel", level)
	self:GetFruits(player) -- turns an old per-fruit save into the one Fruits number
	self:showTree(player)
end

-- Assets.TreeRing (the stands' ring, green) on the ground round the tree, as wide as its canopy plus Padding.
-- Returns its radius (nil without one).
function TreeService:addRing(model: Model, ground: CFrame, treeSize: Vector3): number?
	local settings = self.Config.Ring
	local template = self.Assets:FindFirstChild(settings.Model)
	if not template then
		return nil
	end
	local ring = template:Clone()
	ring.Name = "Ring"
	setDecor(ring)
	local size = ring:GetExtentsSize()
	local width = math.max(treeSize.X, treeSize.Z) + settings.Padding
	ring:ScaleTo(ring:GetScale() * math.clamp(width / math.max(size.X, size.Z), settings.MinScale, settings.MaxScale))
	ring:PivotTo(ground)
	ring.Parent = model
	local ringSize = ring:GetExtentsSize()
	return math.max(ringSize.X, ringSize.Z) / 2
end

-- The count over it ("340/600", gold when it's full) and its fruit on its branches: as many FruitSpots filled as
-- it is full.
function TreeService:showTree(player: Player)
	local tree = self.Trees[player]
	local model = tree and tree.Model
	if not model then
		return
	end
	local count = self:count(player)
	if count == tree.Count then
		return
	end
	tree.Count = count
	local data = self.Config.GetLevel(self:GetLevel(player))
	local share = math.clamp(count / data.Capacity, 0, 1)

	local counter = model:FindFirstChild("FruitCounter", true)
	if counter then
		-- Each screen counts it up to this (TreeController).
		counter:SetAttribute("Full", share >= 1)
		counter:SetAttribute("Count", count)
	end

	local spots = {}
	for _, spot in model:GetDescendants() do
		if spot:IsA("Attachment") and spot.Name == "FruitSpot" then
			table.insert(spots, spot)
		end
	end
	local wanted = if count > 0 then math.max(math.floor(share * #spots + 0.5), 1) else 0
	local folder = model:FindFirstChild("Fruit")
	local shown = if folder then #folder:GetChildren() else 0
	if shown == wanted then
		return
	end
	if folder then
		folder:Destroy()
	end
	local look = self.Config.FruitLooks[data.Fruit]
	local template = look and self.Assets.Fruits:FindFirstChild(look.Model)
	if not template or wanted == 0 then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "Fruit"
	for index = 1, wanted do
		local piece = template:Clone()
		setDecor(piece)
		if piece:IsA("Model") then
			piece:PivotTo(spots[index].WorldCFrame)
		else
			piece.CFrame = spots[index].WorldCFrame
		end
		piece.Parent = folder
	end
	folder.Parent = model
end

function TreeService:loadPlot(player: Player, plot: Model)
	-- A brand-new tree (or one from before it grew fruit) starts growing now.
	if (self.DataService:GetValue(player, "TreeUpdatedAt") or 0) <= 0 then
		self.DataService:GetValueObject(player, "TreeUpdatedAt"):Set(workspace:GetServerTimeNow())
	end
	self:buildTree(player, plot)
end

function TreeService:unloadPlot(player: Player, plot: Model)
	local tree = self.Trees[player]
	if tree then
		self:clear(tree)
	end
	self.Trees[player] = nil
	self.LastCollect[player] = nil
	plot:SetAttribute("TreeLevel", nil)
end

-- Each level's Robux product buys exactly that level, so it only applies as the very next one.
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
			return true
		end
	end
end

-- LifeCycle
function TreeService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.PlotService = knit.GetService("PlotService")
	self.MonetizationService = knit.GetService("MonetizationService")
	self.Assets = ReplicatedStorage:WaitForChild("Assets")
	self:registerProducts()

	self.PlotService.PlotLoaded:Connect(function(player: Player, plot: Model)
		self:loadPlot(player, plot)
	end)
	self.PlotService.PlotUnloaded:Connect(function(player: Player, plot: Model)
		self:unloadPlot(player, plot)
	end)
end

function TreeService:KnitStart()
	-- The fruit grows on the trees as you watch, and owners standing in their tree's ring claim it as it grows.
	task.spawn(function()
		while true do
			task.wait(self.Config.AutoCollect.Interval)
			for player in self.Trees do
				if player.Parent == Players and self.DataService:GetProfile(player) then
					if self:inRing(player) then
						self:collect(player, true)
					end
					self:showTree(player)
				end
			end
		end
	end)
end

return TreeService
