-- Roblox Services
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)

-- Config
local beeEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.beeEffectsConfig)
local beesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beesConfig)

-- Essentials
local beeAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Bees")
local random = Random.new()
local cashButtonLabel = beeEffectsConfig.CashButtonLabel

-- Helper Functions
-- The cash button's "$1.2K" and "Collect", always shown ("$0" when it's empty).
local function setCashShown(gui: BillboardGui, amount: number)
	gui.Amount.Text = `${NumberShortner(amount)}`
	gui.Amount.Visible = true
	gui.Collect.Visible = true
end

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

-->
-- The bees players own and which are active: active ones (up to their plot's MaxBees) fly around their
-- plot (BeeController moves them) and earn their CashPerSecond onto the plot's cash button, which its owner
-- steps on to collect; the rest are tools in their hotbar.
local BeeService = knit.CreateService({
	Name = "BeeService",
	Client = {
		BeesEarned = knit.CreateSignal(), -- ({ [uid]: cash }) to the owner each payout, for the "+$5" over each bee
		Collected = knit.CreateSignal(), -- (touchPart) to everyone when a plot's cash is collected, for its press
	},
	Config = beesConfig,
	Models = {}, -- [player]: { [uid]: the bee flying on their plot }
	CashButtons = {}, -- [plot]: the label over its cash button
	LastCollect = {}, -- [player]: os.clock() of their last collect
	HeldTools = {}, -- [uid]: true while a just-hatched bee's tool waits for its reveal to reach them
})

-- Client Exposed Methods
function BeeService.Client:SetActive(player: Player, uid: string, active: boolean, spot: Vector3?)
	return self.Server:SetActive(player, uid, active, spot)
end

function BeeService.Client:EquipBest(player: Player)
	return self.Server:EquipBest(player)
end

function BeeService.Client:Take(player: Player, uid: string)
	return self.Server:Take(player, uid)
end

-- Public Methods
-- Adds the bee to their backpack (saved straight away). Its tool shows up after toolDelay seconds (a hatched
-- bee's reveal flying to them first). weight: its egg's size (beesConfig.Size); without one it's normal.
function BeeService:GiveBee(player: Player, beeId: string, toolDelay: number?, weight: number?): string
	assert(self.Config.Bees[beeId], `[BeeService] No bee {beeId}`)
	local uid = HttpService:GenerateGUID(false)
	if toolDelay and toolDelay > 0 then
		self.HeldTools[uid] = true
		task.delay(toolDelay, function()
			self.HeldTools[uid] = nil
			if player.Parent == Players then
				self:syncTools(player)
			end
		end)
	end
	self.DataService:GetValueObject(player, "Bees"):Update(function(bees)
		bees[uid] = { Bee = beeId, Active = false, Weight = weight or 1 }
	end)
	self:discover(player)
	return uid
end

-- spot: where they put it out (their mouse on the floor, from the hotbar); it appears there if that's on
-- their plot, otherwise somewhere random on it.
function BeeService:SetActive(player: Player, uid: string, active: boolean, spot: Vector3?)
	local bee = typeof(uid) == "string" and self.DataService:GetValue(player, "Bees")[uid]
	if not bee or typeof(active) ~= "boolean" or bee.Active == active then
		return { Status = false }
	end
	if typeof(spot) ~= "Vector3" then
		spot = nil
	end
	if active and self:countActive(player) >= self.PlotService:GetMaxBees(player) then
		return failed("Your plot is full! Upgrade it to keep more bees out.")
	end

	self.DataService:GetValueObject(player, "Bees"):Update(function(bees)
		bees[uid].Active = active
	end)
	if active then
		self:spawnBee(player, uid, bee.Bee, spot)
	else
		self:despawnBee(player, uid)
	end
	return { Status = true }
end

-- Takes a bee off their plot into their hand (the Take button when they walk up to it).
function BeeService:Take(player: Player, uid: string)
	local response = self:SetActive(player, uid, false)
	if not response.Status then
		return response
	end
	self:syncTools(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, tool in if backpack then backpack:GetChildren() else {} do
		if tool:IsA("Tool") and tool:GetAttribute("BeeUid") == uid and humanoid then
			humanoid:EquipTool(tool)
			break
		end
	end
	return response
end

-- Puts out the highest earning bees, as many as the plot holds.
function BeeService:EquipBest(player: Player)
	local bees = self.DataService:GetValue(player, "Bees")
	local order = {}
	for uid, bee in bees do
		if self.Config.Bees[bee.Bee] then
			table.insert(order, uid)
		end
	end
	table.sort(order, function(a, b)
		return self.Config.Income(bees[a].Bee, bees[a].Weight) > self.Config.Income(bees[b].Bee, bees[b].Weight)
	end)

	local maxBees = self.PlotService:GetMaxBees(player)
	local best = {}
	for index, uid in order do
		best[uid] = index <= maxBees
	end
	self.DataService:GetValueObject(player, "Bees"):Update(function(saved)
		for uid, active in best do
			saved[uid].Active = active
		end
	end)
	for uid, active in best do
		if active and not (self.Models[player] and self.Models[player][uid]) then
			self:spawnBee(player, uid, bees[uid].Bee)
		elseif not active then
			self:despawnBee(player, uid)
		end
	end
	return { Status = true }
end

function BeeService:GetCashPerSecond(player: Player): number
	local total = 0
	for _, bee in self.DataService:GetValue(player, "Bees") or {} do
		if bee.Active and self.Config.Bees[bee.Bee] then
			total += self.Config.Income(bee.Bee, bee.Weight)
		end
	end
	return total
end

-- Private Methods
-- Every bee they own goes in their Index (and stays there after it's sold).
function BeeService:discover(player: Player)
	local discovered = self.DataService:GetValue(player, "DiscoveredBees")
	local new = {}
	for _, bee in self.DataService:GetValue(player, "Bees") do
		if not discovered[bee.Bee] and self.Config.Bees[bee.Bee] then
			new[bee.Bee] = true
		end
	end
	if next(new) then
		self.DataService:GetValueObject(player, "DiscoveredBees"):Update(function(saved)
			for beeId in new do
				saved[beeId] = true
			end
		end)
	end
end

function BeeService:countActive(player: Player): number
	local count = 0
	for _, bee in self.DataService:GetValue(player, "Bees") or {} do
		if bee.Active then
			count += 1
		end
	end
	return count
end

function BeeService:isActive(player: Player, uid: string): boolean
	local bee = self.DataService:GetValue(player, "Bees")[uid]
	return bee ~= nil and bee.Active
end

-- The bee shrunk down, flying somewhere over their plot. Clients move it (it's anchored and the server never
-- touches it again), using the plot's floor in its attributes. From a spot on their plot (an egg, or where
-- they put it out) it starts there and flies off straight away; otherwise it starts somewhere random.
function BeeService:spawnBee(player: Player, uid: string, beeId: string, spot: Vector3?)
	local plot = self.PlotService:GetPlayerPlot(player)
	local area = plot and PlotArea.Get(plot)
	local template = beeAssets:FindFirstChild(self.Config.Bees[beeId].Model)
	if not area or not template then
		warn(`[BeeService] Can't spawn {beeId}: no plot floor or no ReplicatedStorage.Assets.Bees model`)
		return
	end
	self:despawnBee(player, uid)

	local plotConfig = self.Config.Plot
	local saved = self.DataService:GetValue(player, "Bees")[uid]
	local weight = saved and saved.Weight or 1
	local bee = template:Clone()
	bee.Name = beeId
	-- As big as its size shows, from the model's own scale (some are authored at a scale other than 1).
	bee:ScaleTo(bee:GetScale() * plotConfig.Scale * self.Config.ShownScale(weight))
	bee:SetAttribute("Weight", weight)
	for _, part in bee:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end
	end
	-- Big ones fly high enough to clear the floor, from the start (where you put it out, at that height).
	local height = self.Config.FlyHeight(bee, plotConfig.HoverHeight + random:NextNumber(-1, 1) * plotConfig.HeightVariation)
	local fromSpot = spot ~= nil and PlotArea.Contains(area, spot)
	local start = if fromSpot
		then Vector3.new(spot.X, area.Center.Y + height, spot.Z)
		else PlotArea.RandomPoint(area, plotConfig.EdgeMargin, random) + Vector3.new(0, height, 0)
	bee:PivotTo(CFrame.new(start) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0))
	bee:SetAttribute("FlyOut", fromSpot)
	bee:SetAttribute("BeeUid", uid)
	bee:SetAttribute("FlyHeight", height)
	bee:SetAttribute("AreaCenter", area.Center)
	bee:SetAttribute("AreaHalf", area.Half)
	bee.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	self:addBuzz(bee)
	bee:AddTag("PlotBee")
	bee:AddTag("AnimatedBee")

	local folder = plot:FindFirstChild("Bees")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Bees"
		folder.Parent = plot
	end
	bee.Parent = folder
	self.Models[player] = self.Models[player] or {}
	self.Models[player][uid] = bee
	self:updateIncome(player)
end

-- Its buzz, looping from a random point so bees side by side don't buzz in sync.
function BeeService:addBuzz(bee: Model)
	local root = bee.PrimaryPart or bee:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return
	end
	local settings = beeEffectsConfig.PlotBuzz
	local buzz = Instance.new("Sound")
	buzz.Name = "Buzz"
	buzz.SoundId = settings.Id
	buzz.Volume = settings.Volume
	buzz.Looped = true
	buzz.RollOffMode = Enum.RollOffMode.Linear
	buzz.RollOffMinDistance = settings.FullVolumeDistance
	buzz.RollOffMaxDistance = settings.MaxDistance
	buzz.Parent = root
	buzz.TimePosition = random:NextNumber(0, 2)
	buzz:Play()
end

function BeeService:despawnBee(player: Player, uid: string)
	local models = self.Models[player]
	if models and models[uid] then
		models[uid]:Destroy()
		models[uid] = nil
	end
	self:updateIncome(player)
end

-- Bees that aren't out on the plot are tools in their hotbar (one per bee, the bee itself in their hand);
-- using one puts it back out on the plot (BeeController asks SetActive).
function BeeService:syncTools(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local bees = self.DataService:GetProfile(player) and self.DataService:GetValue(player, "Bees")
	if not backpack or not bees then
		return
	end

	local tools = {}
	for _, container in { backpack, player.Character } do
		for _, tool in if container then container:GetChildren() else {} do
			if tool:IsA("Tool") and tool:GetAttribute("BeeUid") then
				local uid = tool:GetAttribute("BeeUid")
				if bees[uid] and not bees[uid].Active then
					tools[uid] = tool
				else
					tool:Destroy()
				end
			end
		end
	end

	for uid, bee in bees do
		local config = self.Config.Bees[bee.Bee]
		if not bee.Active and not tools[uid] and config and not self.HeldTools[uid] then
			local tool = self:makeTool(uid, bee.Bee, bee.Weight or 1)
			if tool then
				tool.Parent = backpack
			end
		end
	end
end

-- The bee model shrunk into a tool: its root part is the Handle, the rest hangs off it by its own joints.
function BeeService:makeTool(uid: string, beeId: string, weight: number): Tool?
	local config = self.Config.Bees[beeId]
	local template = beeAssets:FindFirstChild(config.Model)
	local bee = template and template:Clone()
	local root = bee and bee:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	bee:ScaleTo(bee:GetScale() * self.Config.ToolScale * self.Config.ShownScale(weight)) -- as big as it looks on the plot

	local tool = Instance.new("Tool")
	tool.Name = config.Name
	tool.CanBeDropped = false
	-- Held by its bottom, so it sits up on the hand instead of halfway through it.
	local boxCFrame, boxSize = bee:GetBoundingBox()
	local bottom = root.CFrame:PointToObjectSpace(boxCFrame.Position - Vector3.new(0, boxSize.Y / 2, 0))
	tool.Grip = CFrame.new(0, bottom.Y - self.Config.HoldGap, 0)
	-- Shown when hovering its hotbar slot.
	tool.ToolTip = `{config.Name} · {config.Rarity} · {self.Config.WeightText(beeId, weight)}`
	tool:SetAttribute("BeeUid", uid)
	tool:SetAttribute("BeeId", beeId) -- the hotbar shows its $/s and weight from these
	tool:SetAttribute("Weight", weight)
	root.Name = "Handle"
	for _, child in bee:GetChildren() do
		child.Parent = tool
	end
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
		end
	end
	bee:Destroy()
	return tool
end

-- The plot overhead's $/s.
function BeeService:updateIncome(player: Player)
	local plot = self.PlotService:GetPlayerPlot(player)
	local overhead = plot and plot:FindFirstChild("OverheadUI")
	local label = overhead and overhead:FindFirstChild("CashPerSecond", true)
	if label and label:IsA("TextLabel") and self.DataService:GetProfile(player) then
		label.Text = `${NumberShortner(self:GetCashPerSecond(player))}/s`
	end
end

function BeeService:loadPlot(player: Player)
	for uid, bee in self.DataService:GetValue(player, "Bees") or {} do
		if bee.Active and self.Config.Bees[bee.Bee] then
			self:spawnBee(player, uid, bee.Bee)
		end
	end
	self:updateIncome(player)
	if self.Config.CashButton.Enabled then
		self:updateCashButton(player)
	else
		self:payStoredCash(player)
	end
end

function BeeService:unloadPlot(player: Player, plot: Model)
	for _, bee in self.Models[player] or {} do
		bee:Destroy()
	end
	self.Models[player] = nil
	self.LastCollect[player] = nil
	local gui = self.CashButtons[plot]
	if gui then
		setCashShown(gui, 0) -- ready for whoever gets the plot next
	end
end

-- LifeCycle
function BeeService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.PlotService = knit.GetService("PlotService")
	self.CashService = knit.GetService("CashService")

	self.PlayerService = knit.GetService("PlayerService")

	self.PlotService.PlotLoaded:Connect(function(player: Player)
		self:discover(player) -- bees owned from before there was an Index
		self:loadPlot(player)
		self.DataService:GetValueObject(player, "Bees").Changed:Connect(function()
			self:syncTools(player)
		end)
	end)
	self.PlayerService.CharacterAdded:Connect(function(player: Player)
		self:syncTools(player)
	end)
	self.PlotService.PlotUnloaded:Connect(function(player: Player, plot: Model)
		self:unloadPlot(player, plot)
	end)
end

-- Cash button ----------------------------------------------------------------------------------------------

-- The "$1.2K / Collect" over a plot's cash button.
function BeeService:setupCashButton(plot: Model)
	local button = plot:FindFirstChild("CashButton")
	local touchPart = button and button:FindFirstChild("TouchPart")
	if not touchPart or not touchPart:IsA("BasePart") then
		return
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "CashButtonUI"
	gui.Size = cashButtonLabel.Size
	-- Straight up from it (the offset turns with the part, and the button is a cylinder on its side).
	gui.StudsOffsetWorldSpace = touchPart.CFrame:VectorToObjectSpace(Vector3.new(0, cashButtonLabel.Height, 0))
	gui.LightInfluence = 0
	gui.MaxDistance = self.Config.CashButton.MaxDistance -- only its owner sees it (PlotController hides it for others)
	local function makeText(name: string, text: string, color: Color3, position: UDim2, size: UDim2)
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Position = position
		label.Size = size
		label.FontFace = cashButtonLabel.Font
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = text
		local outline = Instance.new("UIStroke")
		outline.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
		outline.Thickness = cashButtonLabel.Outline
		outline.Parent = label
		label.Parent = gui
	end
	makeText("Amount", "$0", cashButtonLabel.AmountColor, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.6))
	makeText("Collect", "Collect", Color3.new(1, 1, 1), UDim2.fromScale(0, 0.6), UDim2.fromScale(1, 0.4))
	setCashShown(gui, 0)
	gui.Parent = touchPart
	self.CashButtons[plot] = gui

	touchPart.Touched:Connect(function(hit: BasePart)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player and self.PlotService:GetPlayerPlot(player) == plot then
			self:collect(player)
		end
	end)
end

-- Their bees' earnings into their cash (the HUD's full cash burst: they collected it themselves).
function BeeService:collect(player: Player)
	local now = os.clock()
	if now - (self.LastCollect[player] or 0) < self.Config.CashButton.Cooldown then
		return
	end
	local stored = self.DataService:GetProfile(player) and self.DataService:GetValueObject(player, "BeeCash")
	local amount = stored and stored:Get() or 0
	if amount <= 0 then
		return
	end
	self.LastCollect[player] = now
	stored:Set(0)
	self.CashService:ManipulatePlayerCash(player, amount, "Addition")
	self:updateCashButton(player)
	local plot = self.PlotService:GetPlayerPlot(player)
	local gui = plot and self.CashButtons[plot]
	if gui then
		self.Client.Collected:FireAll(gui.Parent)
	end
end

function BeeService:updateCashButton(player: Player)
	local plot = self.PlotService:GetPlayerPlot(player)
	local gui = plot and self.CashButtons[plot]
	if gui and self.DataService:GetProfile(player) then
		setCashShown(gui, math.floor(self.DataService:GetValue(player, "BeeCash") or 0))
	end
end

-- Active bees pay out every second onto their cash button, with each bee's share sent to its owner for
-- the "+$5" over it.
function BeeService:payOut(player: Player)
	local income = self:GetCashPerSecond(player)
	if income <= 0 then
		return
	end
	if self.Config.CashButton.Enabled then
		local stored = self.DataService:GetValueObject(player, "BeeCash")
		stored:Set((stored:Get() or 0) + income)
		self:updateCashButton(player)
	else
		-- Straight into their cash (passive: the HUD just counts it up).
		self.CashService:ManipulatePlayerCash(player, income, "Addition", nil, true)
	end

	local bees = self.DataService:GetValue(player, "Bees")
	local earned = {}
	for uid in self.Models[player] do
		local bee = bees[uid]
		if bee and self.Config.Bees[bee.Bee] then
			earned[uid] = self.Config.Income(bee.Bee, bee.Weight)
		end
	end
	self.Client.BeesEarned:Fire(player, earned)
end

-- With the cash button on standby (beesConfig.CashButton.Enabled false), each plot's CashButton model is put away
-- in ServerStorage.DisabledCashButtons (renamed after its plot), kept for if it's turned back on.
function BeeService:storeCashButtons(plots: Instance)
	local storage = ServerStorage:FindFirstChild("DisabledCashButtons")
	if not storage then
		storage = Instance.new("Folder")
		storage.Name = "DisabledCashButtons"
		storage.Parent = ServerStorage
	end
	for index, plot in plots:GetChildren() do
		local button = plot:FindFirstChild("CashButton")
		if button then
			button.Name = `{plot.Name}_{index}`
			button.Parent = storage
		end
	end
end

-- Cash left on their button from when it was on goes straight to them.
function BeeService:payStoredCash(player: Player)
	local stored = self.DataService:GetValueObject(player, "BeeCash")
	local amount = stored and stored:Get() or 0
	if amount > 0 then
		stored:Set(0)
		self.CashService:ManipulatePlayerCash(player, amount, "Addition", nil, true)
	end
end

function BeeService:KnitStart()
	local plots = workspace:WaitForChild("Plots")
	if self.Config.CashButton.Enabled then
		for _, plot in plots:GetChildren() do
			self:setupCashButton(plot)
		end
	else
		self:storeCashButtons(plots)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			for player in self.Models do
				if player.Parent == Players and self.DataService:GetProfile(player) then
					self:payOut(player)
				end
			end
		end
	end)
end

return BeeService
