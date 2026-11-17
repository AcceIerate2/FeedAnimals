-- Roblox Services
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)
local testingConfig = require(ReplicatedStorage.src.GameConfiguration.General.testingConfig)

-- Helper Functions
local function notify(message: string, success: boolean)
	return if success then notificationConfig.Succeeded(message) else notificationConfig.Failed(message)
end


local function offsetToVector(offset): Vector3
	return Vector3.new(offset[1], offset[2], offset[3])
end

-->
-- Eggs from their pickup to their animal: the saved egg inventory (one tool per egg type in the backpack),
-- placing them to grow on your plot, and hatching them once they've grown (AnimalService takes the animal).
local EggService = knit.CreateService({
	Name = "EggService",
	Client = {
		Hatched = knit.CreateSignal(), -- (eggId, animalId) to the player who hatched it, for the reveal
	},
	Config = eggsConfig,
	PlacedParts = {}, -- [player]: { [uid]: the egg on their plot }
})

-- Client Exposed Methods
function EggService.Client:PlaceEgg(player: Player, eggId: string, position: Vector3, weight: number?)
	return self.Server:PlaceEgg(player, eggId, position, weight)
end

function EggService.Client:Hatch(player: Player, uid: string)
	return self.Server:Hatch(player, uid)
end

-- Public Methods
-- An egg (on the ground, on plots and in hand): an invisible part the size of the egg, which each player's
-- EggVisualController draws as its egg model (eggsConfig.Template) and animates. Its colour is
-- the egg's, for the shell pieces when it hatches.
function EggService:MakeEggPart(eggId: string, size: Vector3): Part
	local egg = Instance.new("Part")
	egg.Size = size
	egg.Color = self.Config.Eggs[eggId].Color
	egg.Material = Enum.Material.SmoothPlastic
	egg.Transparency = 1
	egg.CanCollide = false
	egg.CastShadow = false
	egg:SetAttribute("EggId", eggId)
	egg:SetAttribute("Rarity", self.Config.Eggs[eggId].Rarity) -- shown over it
	egg:SetAttribute("Mutation", self.Config.Eggs[eggId].Mutation)
	egg:AddTag("EggVisual")
	return egg
end

-- weight: the egg's (rolled when a boss dropped it); without one, each egg gets a new roll.
function EggService:GiveEgg(player: Player, eggId: string, amount: number?, weight: number?)
	assert(self.Config.Eggs[eggId], `[EggService] No egg {eggId}`)
	amount = amount or 1
	local held = self:heldWeights(player, eggId)
	for _ = 1, amount do
		table.insert(held, weight or animalsConfig.RollWeight(self.Config.Eggs[eggId].Animal))
	end
	self.DataService:GetValueObject(player, "EggWeights"):Update(function(weights)
		weights[eggId] = held
	end)
	self.DataService:GetValueObject(player, "Eggs"):Update(function(eggs)
		eggs[eggId] = (eggs[eggId] or 0) + amount
	end)
end

-- Takes these of their eggs of this kind away (by weight; eggs it can't find don't count), keeping their
-- counts and weights in step. Returns how many it took.
function EggService:TakeEggs(player: Player, eggId: string, weights: { number }): number
	local held = self:heldWeights(player, eggId)
	local taken = 0
	for _, weight in weights do
		local index = table.find(held, weight)
		if index then
			table.remove(held, index)
			taken += 1
		end
	end
	if taken == 0 then
		return 0
	end
	self.DataService:GetValueObject(player, "EggWeights"):Update(function(saved)
		saved[eggId] = if #held > 0 then held else nil
	end)
	self.DataService:GetValueObject(player, "Eggs"):Update(function(eggs)
		eggs[eggId] = if #held > 0 then #held else nil
	end)
	return taken
end

-- Their eggs of this kind, lightest first (eggsConfig.HeldWeights).
function EggService:heldWeights(player: Player, eggId: string): { number }
	return self.Config.HeldWeights(
		self.DataService:GetValue(player, "Eggs"),
		self.DataService:GetValue(player, "EggWeights"),
		eggId
	)
end

-- weight: which of their eggs of that kind (the one in their hand); without it, their biggest.
function EggService:PlaceEgg(player: Player, eggId: string, position: Vector3, weight: number?)
	if typeof(eggId) ~= "string" or typeof(position) ~= "Vector3" or not self.Config.Eggs[eggId] then
		return { Status = false }
	end
	local plot = self.PlotService:GetPlayerPlot(player)
	local area = plot and PlotArea.Get(plot)
	if not area then
		return { Status = false }
	end
	local held = self:heldWeights(player, eggId)
	if typeof(weight) ~= "number" or not table.find(held, weight) then
		weight = held[#held]
	end
	if not weight then
		return notify(`Egg {notificationConfig.Bad("Not Found")}!`, false)
	end
	-- The room it needs: as big as it grows.
	local size = self.Config.ShownSize(eggId, weight) * self.Config.Grow.Multiplier

	local placed = self.DataService:GetValue(player, "PlacedEggs")
	local count = 0
	for _ in placed do
		count += 1
	end
	if count >= self.Config.MaxPlaced then
		return notify(`Max {notificationConfig.Highlight(`{self.Config.MaxPlaced} Eggs`)} Growing!`, false)
	end

	-- On the floor, all of it inside the fences, and clear of the other eggs (by their sizes).
	local spot = Vector3.new(position.X, area.Center.Y + self.Config.Size.Y / 2, position.Z)
	if not PlotArea.Contains(area, spot, self.Config.EdgeMargin + size.X / 2) then
		return notify(if size.X / 2 >= math.min(area.Half.X, area.Half.Y) - self.Config.EdgeMargin
			then `Egg {notificationConfig.Bad("Too Big")}!`
			else `Place It On {notificationConfig.Highlight("Your Plot")}!`, false)
	end
	for _, part in self.PlacedParts[player] or {} do
		local apart = ((part.Position - spot) * Vector3.new(1, 0, 1)).Magnitude
		if apart < (part.Size.X * self.Config.Grow.Multiplier + size.X) / 2 + self.Config.Spacing then
			return notify(`{notificationConfig.Bad("Too Close")} To Another Egg!`, false)
		end
	end

	local uid = HttpService:GenerateGUID(false)
	local offset = plot:GetPivot():PointToObjectSpace(spot)
	-- Its size (animalsConfig.Size): its animal hatches just as big.
	local data = {
		Egg = eggId,
		Offset = { offset.X, offset.Y, offset.Z },
		PlacedAt = os.time(),
		Weight = weight,
	}
	-- Their tutorial egg grows in moments (tutorialConfig.TutorialGrowTime).
	if self.TutorialService:GetGoal(player) == "PlaceEgg" then
		local growTime = self.Config.GrowTimeFor(eggId, weight)
		data.PlacedAt -= math.max(growTime - self.TutorialService.Config.TutorialGrowTime, 0)
	end
	self:TakeEggs(player, eggId, { weight })
	self.DataService:GetValueObject(player, "PlacedEggs"):Update(function(eggs)
		eggs[uid] = data
	end)
	self:spawnPlacedEgg(player, plot, uid, data)
	return { Status = true }
end

function EggService:Hatch(player: Player, uid: string)
	local part = self.PlacedParts[player] and self.PlacedParts[player][uid]
	local data = typeof(uid) == "string" and self.DataService:GetValue(player, "PlacedEggs")[uid]
	if not part or not data or part:GetAttribute("Hatching") then
		return { Status = false }
	end
	if os.time() < data.PlacedAt + self.Config.GrowTimeFor(data.Egg, data.Weight) then
		return notify(`Egg Not {notificationConfig.Highlight("Ready")} Yet!`, false)
	end

	-- The animal is theirs straight away (saved even if they leave mid-hatch); the clients rock the egg, burst
	-- it, and show the animal rising out and flying to them; its tool shows up as it arrives.
	part:SetAttribute("Hatching", true)
	self.DataService:GetValueObject(player, "PlacedEggs"):Update(function(eggs)
		eggs[uid] = nil
	end)
	local egg = self.Config.Eggs[data.Egg]
	-- Once the reveal's over it lands where its egg was, out on their plot (in their backpack if the plot's full).
	self.AnimalService:GiveAnimal(player, egg.Animal, self.Config.RevealDuration(), data.Weight, egg.Mutation, part.Position)
	task.delay(self.Config.HatchTime, function()
		local parts = self.PlacedParts[player]
		if parts then
			parts[uid] = nil
		end
		part:Destroy()
		if player.Parent == Players then
			self.Client.Hatched:Fire(player, data.Egg, egg.Animal)
		end
	end)
	return { Status = true }
end

-- Every growing egg finishes now (the Grow All product).
function EggService:GrowAll(player: Player)
	local now = os.time()
	self.DataService:GetValueObject(player, "PlacedEggs"):Update(function(eggs)
		for _, egg in eggs do
			egg.PlacedAt = math.min(egg.PlacedAt, now - self.Config.GrowTimeFor(egg.Egg, egg.Weight))
		end
	end)
	for uid, egg in self.DataService:GetValue(player, "PlacedEggs") do
		local part = self.PlacedParts[player] and self.PlacedParts[player][uid]
		if part then
			part:SetAttribute("ReadyAt", egg.PlacedAt + self.Config.GrowTimeFor(egg.Egg, egg.Weight))
		end
	end
end

-- Private Methods
function EggService:spawnPlacedEgg(player: Player, plot: Model, uid: string, data)
	local egg = self.Config.Eggs[data.Egg]
	local weight = data.Weight or 1 -- eggs placed before weights count as normal
	local size = self.Config.ShownSize(data.Egg, weight) -- as placed; clients grow it from there (eggsConfig.Grow)
	local part = self:MakeEggPart(data.Egg, size)
	part.Name = "Egg"
	part.Anchored = true
	-- Its saved spot is for a normal-sized egg: raised (or lowered) so it still sits on the floor.
	-- Turned to face the plot's gate (EggVisualController draws its model turned with it).
	part.CFrame = CFrame.new(
		plot:GetPivot():PointToWorldSpace(offsetToVector(data.Offset))
			+ Vector3.new(0, (size.Y - self.Config.Size.Y) / 2, 0)
	) * PlotArea.GateFacing(plot)
	part:SetAttribute("EggUid", uid)
	part:SetAttribute("EggId", data.Egg)
	part:SetAttribute("Weight", weight)
	part:SetAttribute("EggName", egg.Name)
	part:SetAttribute("OwnerUserId", player.UserId)
	part:SetAttribute("ReadyAt", data.PlacedAt + self.Config.GrowTimeFor(data.Egg, weight))

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Hatch"
	prompt.ObjectText = `{egg.Name} Egg`
	prompt.HoldDuration = 0.3
	-- From its side, however big it grows.
	prompt.MaxActivationDistance = 10 + (size.X * self.Config.Grow.Multiplier - self.Config.Size.X) / 2
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false -- turned on once it's grown
	-- Low on it, so it's in reach however big it is (each screen keeps it there as it grows).
	local spot = Instance.new("Attachment")
	spot.Name = "PromptSpot"
	spot.Position = self.Config.PromptOffset(size.Y)
	spot.Parent = part
	prompt.Parent = spot
	prompt.Triggered:Connect(function(triggeredBy: Player)
		if triggeredBy == player then
			self:Hatch(player, uid)
		end
	end)

	part:AddTag("PlacedEgg")
	part.Parent = self:getFolder(plot, "PlacedEggs")
	self.PlacedParts[player] = self.PlacedParts[player] or {}
	self.PlacedParts[player][uid] = part
end

function EggService:getFolder(plot: Model, name: string): Folder
	local folder = plot:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = plot
	end
	return folder
end

-- One tool per egg they hold, like ClimbForAnimals: each its own size in hand, with its kg on it, so eggs of
-- different sizes are told apart. Kept in step with their saved inventory (matched by size).
function EggService:syncTools(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local eggs = self.DataService:GetProfile(player) and self.DataService:GetValue(player, "Eggs")
	if not backpack or not eggs then
		return
	end

	-- What they hold, by kind: the sizes that still need a tool.
	local needed = {}
	for eggId in eggs do
		if self.Config.Eggs[eggId] then
			needed[eggId] = self:heldWeights(player, eggId)
		end
	end
	for _, container in { backpack, player.Character } do
		for _, tool in if container then container:GetChildren() else {} do
			local eggId = tool:IsA("Tool") and tool:GetAttribute("EggId")
			if not eggId then
				continue
			end
			local sizes = needed[eggId]
			local index = sizes and table.find(sizes, tool:GetAttribute("Weight"))
			if index then
				table.remove(sizes, index) -- this one's still held
			else
				tool:Destroy() -- placed, sold, or an old one-per-kind tool
			end
		end
	end

	for eggId, sizes in needed do
		local egg = self.Config.Eggs[eggId]
		for _, weight in sizes do
			local tool = Instance.new("Tool")
			tool.Name = `{egg.Name} Egg`
			tool.CanBeDropped = false
			tool.ToolTip = `{egg.Name} Egg · {egg.Rarity} · {animalsConfig.WeightText(egg.Animal, weight)}`
			tool:SetAttribute("EggId", eggId)
			tool:SetAttribute("Weight", weight)
			local handle = self:MakeEggPart(eggId, self.Config.ShownSize(eggId, weight) * self.Config.HeldScale)
			handle.Name = "Handle"
			-- Held by its bottom, so it sits up on the hand instead of halfway through it.
			tool.Grip = CFrame.new(0, -handle.Size.Y / 2 - animalsConfig.HoldGap, 0)
			handle.Massless = true
			handle.Parent = tool
			tool.Parent = backpack
		end
	end
end

-- Turns on each egg's Hatch prompt as it finishes growing.
function EggService:updatePrompts()
	local now = workspace:GetServerTimeNow()
	for _, parts in self.PlacedParts do
		for _, part in parts do
			local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt then
				prompt.Enabled = now >= part:GetAttribute("ReadyAt") and not part:GetAttribute("Hatching")
			end
		end
	end
end

function EggService:loadPlot(player: Player, plot: Model)
	-- Eggs that aren't in the config anymore (renamed or removed) are dropped.
	for _, key in { "Eggs", "PlacedEggs" } do
		self.DataService:GetValueObject(player, key):Update(function(eggs)
			for id, egg in eggs do
				local eggId = if key == "Eggs" then id else egg.Egg
				if not self.Config.Eggs[eggId] then
					eggs[id] = nil
				end
			end
		end)
	end

	for uid, data in self.DataService:GetValue(player, "PlacedEggs") or {} do
		self:spawnPlacedEgg(player, plot, uid, data)
	end
end

function EggService:unloadPlot(player: Player)
	for _, part in self.PlacedParts[player] or {} do
		part:Destroy()
	end
	self.PlacedParts[player] = nil
end

function EggService:registerProducts()
	local productId = self.Config.GrowAllProductId
	if productId and productId ~= 0 then
		self.MonetizationService.ProductIds[productId] = function(player: Player)
			self:GrowAll(player)
			return true
		end
	end
end

-- LifeCycle
-- Testing (testingConfig.EggOnJoin): an egg every time they join.
function EggService:giveTestEgg(player: Player)
	local settings = testingConfig.EggOnJoin
	if not settings.Enabled or (settings.StudioOnly and not RunService:IsStudio()) then
		return
	end
	if not self.Config.Eggs[settings.Egg] then
		warn(`[EggService] testingConfig.EggOnJoin: no egg "{settings.Egg}"`)
		return
	end
	self:GiveEgg(player, settings.Egg, settings.Amount or 1, settings.Weight)
	self:syncTools(player)
end

function EggService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.PlotService = knit.GetService("PlotService")
	self.PlayerService = knit.GetService("PlayerService")
	self.AnimalService = knit.GetService("AnimalService")
	self.MonetizationService = knit.GetService("MonetizationService")
	self.TutorialService = knit.GetService("TutorialService")
	self:registerProducts()

	self.PlotService.PlotLoaded:Connect(function(player: Player, plot: Model)
		self:loadPlot(player, plot)
		self.DataService:GetValueObject(player, "Eggs").Changed:Connect(function()
			self:syncTools(player)
		end)
		self:giveTestEgg(player)
	end)
	self.PlotService.PlotUnloaded:Connect(function(player: Player)
		self:unloadPlot(player)
	end)
	self.PlayerService.CharacterAdded:Connect(function(player: Player)
		self:syncTools(player)
	end)
end

function EggService:KnitStart()
	task.spawn(function()
		while true do
			self:updatePrompts()
			task.wait(0.5)
		end
	end)
end

return EggService
