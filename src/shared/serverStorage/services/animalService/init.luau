-- Roblox Services
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Packages
local Signal = require(ReplicatedStorage.src.Packages.Signal)
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)

-- Config
local animalAnimationsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalAnimationsConfig)
local animalEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.animalEffectsConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)
local genderConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.genderConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local offlineConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.offlineConfig)
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)

-- Essentials
local random = Random.new()
local cashButtonLabel = animalEffectsConfig.CashButtonLabel

-- Helper Functions
-- The cash button's "$1.2K" and "Collect", always shown ("$0" when it's empty).
local function setCashShown(gui: BillboardGui, amount: number)
	gui.Amount.Text = `${NumberShortner(amount)}`
	gui.Amount.Visible = true
	gui.Collect.Visible = true
end

local failed = notificationConfig.Failed

-- A copy of the animal's model at this scale, ready to be shown: nothing collides or gets in the way, and it's
-- anchored unless it's going in a tool.
local function cloneAnimal(template: Model, scale: number, anchored: boolean): Model
	local model = template:Clone()
	model:ScaleTo(scale)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = anchored
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end
	end
	return model
end

-->
-- The animals players own and which are active: active ones (up to their plot's MaxAnimals) wander around their
-- plot (AnimalController moves them) and earn their CashPerSecond onto the plot's cash button, which its owner
-- steps on to collect; the rest are tools in their hotbar.
local AnimalService = knit.CreateService({
	Name = "AnimalService",
	Client = {
		AnimalsEarned = knit.CreateSignal(), -- ({ [uid]: cash }) to the owner each payout, for the "+$5" over each animal
		Collected = knit.CreateSignal(), -- (touchPart) to everyone when a plot's cash is collected, for its press
		Notify = knit.CreateSignal(), -- (notificationData): a hatched animal couldn't go out on their full plot
	},
	Config = animalsConfig,
	CashCollected = Signal.new(), -- (player, amount) whenever they collect their cash button (TutorialService)
	Models = {}, -- [player]: { [uid]: the animal on their plot }
	CashButtons = {}, -- [plot]: the label over its cash button
	LastCollect = {}, -- [player]: os.clock() of their last collect
	HeldTools = {}, -- [uid]: true while a just-hatched animal's tool waits for its reveal to reach them
	FaceOwner = {}, -- [uid]: true while a just-hatched animal is put out (it starts facing them, as its reveal did)
})

-- Client Exposed Methods
function AnimalService.Client:SetActive(player: Player, uid: string, active: boolean, spot: Vector3?)
	return self.Server:SetActive(player, uid, active, spot)
end

function AnimalService.Client:EquipBest(player: Player)
	return self.Server:EquipBest(player)
end

function AnimalService.Client:Take(player: Player, uid: string)
	return self.Server:Take(player, uid)
end

-- Public Methods
-- Adds the animal to their backpack (saved straight away). Its tool shows up after toolDelay seconds (a hatched
-- animal's reveal playing first). weight: its egg's size (animalsConfig.Size); without one it's normal.
-- mutation: its egg's (animalsConfig.Mutations); without one it's Normal.
-- placeAt: put it out on their plot there instead once toolDelay is up (a hatched animal lands where its egg
-- was); if their plot's full it goes in their backpack after all.
function AnimalService:GiveAnimal(
	player: Player,
	animalId: string,
	toolDelay: number?,
	weight: number?,
	mutation: string?,
	placeAt: Vector3?
): string
	assert(self.Config.Animals[animalId], `[AnimalService] No animal {animalId}`)
	local uid = HttpService:GenerateGUID(false)
	if (toolDelay and toolDelay > 0) or placeAt then
		self.HeldTools[uid] = true
		task.delay(toolDelay or 0, function()
			self.HeldTools[uid] = nil
			if player.Parent ~= Players then
				return
			end
			if placeAt then
				self.FaceOwner[uid] = true
				local placed = self:SetActive(player, uid, true, placeAt)
				self.FaceOwner[uid] = nil
				if not placed.Status and placed.NotificationData then
					self.Client.Notify:Fire(player, notificationConfig.Make(
						`Plot {notificationConfig.Bad("Full")}! Sent To {notificationConfig.Highlight("Backpack")}`,
						"Generic"
					))
				end
			end
			self:syncTools(player)
		end)
	end
	self.DataService:GetValueObject(player, "Animals"):Update(function(animals)
		animals[uid] = {
			Animal = animalId,
			Active = false,
			Weight = weight or 1,
			Mutation = self.Config.MutationOf(mutation),
			Gender = genderConfig.Roll(random:NextNumber()),
		}
	end)
	self:discover(player)
	return uid
end

-- spot: where they put it out (their mouse on the floor, from the hotbar); it appears there if that's on
-- their plot, otherwise somewhere random on it.
function AnimalService:SetActive(player: Player, uid: string, active: boolean, spot: Vector3?)
	local animal = typeof(uid) == "string" and self.DataService:GetValue(player, "Animals")[uid]
	if not animal or typeof(active) ~= "boolean" or animal.Active == active then
		return { Status = false }
	end
	if typeof(spot) ~= "Vector3" then
		spot = nil
	end
	if active and self:countActive(player) >= self.PlotService:GetMaxAnimals(player) then
		return failed(`Plot {notificationConfig.Bad("Full")}!`)
	end

	self.DataService:GetValueObject(player, "Animals"):Update(function(animals)
		animals[uid].Active = active
	end)
	if active then
		self:spawnAnimal(player, uid, spot)
	else
		self:despawnAnimal(player, uid)
	end
	return { Status = true }
end

-- Takes an animal off their plot into their hand (the Equip button when they walk up to it).
function AnimalService:Take(player: Player, uid: string)
	local response = self:SetActive(player, uid, false)
	if not response.Status then
		return response
	end
	self:syncTools(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, tool in if backpack then backpack:GetChildren() else {} do
		if tool:IsA("Tool") and tool:GetAttribute("AnimalUid") == uid and humanoid then
			humanoid:EquipTool(tool)
			break
		end
	end
	return response
end

-- Puts out the highest earning animals, as many as the plot holds.
function AnimalService:EquipBest(player: Player)
	local animals = self.DataService:GetValue(player, "Animals")
	local order = {}
	local incomes = {}
	for uid, animal in animals do
		if self.Config.Animals[animal.Animal] then
			table.insert(order, uid)
			incomes[uid] = self.Config.Income(animal.Animal, animal.Weight, animal.Mutation, animal.BaseWeight)
		end
	end
	table.sort(order, function(a, b)
		return incomes[a] > incomes[b]
	end)

	local maxAnimals = self.PlotService:GetMaxAnimals(player)
	local best = {}
	for index, uid in order do
		best[uid] = index <= maxAnimals
	end
	self.DataService:GetValueObject(player, "Animals"):Update(function(saved)
		for uid, active in best do
			saved[uid].Active = active
		end
	end)
	for uid, active in best do
		if active and not (self.Models[player] and self.Models[player][uid]) then
			self:spawnAnimal(player, uid)
		elseif not active then
			self:despawnAnimal(player, uid)
		end
	end
	return { Status = true }
end

-- Changes one of their animals' size (feeding, TreeService): saved, and if it's out on their plot its Weight
-- attribute changes and each screen grows it where it stands (AnimalController). The server doesn't rescale it:
-- clients move it, and the server's parts replicating in over a few frames while a client moves it tore it apart.
function AnimalService:SetWeight(player: Player, uid: string, weight: number)
	local saved = self.DataService:GetValue(player, "Animals")[uid]
	if not saved then
		return
	end
	self.DataService:GetValueObject(player, "Animals"):Update(function(animals)
		animals[uid].Weight = weight
	end)
	local model = self.Models[player] and self.Models[player][uid]
	if model then
		model:SetAttribute("Weight", weight)
	end
	self:updateIncome(player)
end

-- Everything multiplying their animals' income: the x2 Money pass, and the x2 Cash boost while it runs.
function AnimalService:IncomeMultiplier(player: Player): number
	local boostUntil = self.DataService:GetValue(player, "CashBoostUntil")
	local boost = if typeof(boostUntil) == "number" and boostUntil > os.time() then shopConfig.CashBoostMultiplier else 1
	-- Friend Boost: friends in the server (FriendBoostService sets it; friendBoostConfig).
	local friends = player:GetAttribute("FriendBoost")
	-- A Cash event (EventService) doubles it for everyone while it's on.
	local event = knit.GetService("EventService"):Multiplier("Cash")
	return shopConfig.CashMultiplier(player) * boost * (if typeof(friends) == "number" and friends >= 1 then friends else 1) * event
end

-- lasting: only what always applies (x2 Money), not a timed boost (for offline earnings).
function AnimalService:GetCashPerSecond(player: Player, lasting: boolean?): number
	local total = 0
	for _, animal in self.DataService:GetValue(player, "Animals") or {} do
		if animal.Active and self.Config.Animals[animal.Animal] then
			total += self.Config.Income(animal.Animal, animal.Weight, animal.Mutation, animal.BaseWeight)
		end
	end
	if lasting then
		return total * shopConfig.CashMultiplier(player) -- x2 Money
	end
	return total * self:IncomeMultiplier(player) -- x2 Money, the x2 Cash boost and the Friend Boost
end

-- Private Methods
-- Animals from before genders get one, for good (and so does any whose saved one isn't a gender).
function AnimalService:assignGenders(player: Player)
	local animals = self.DataService:GetValue(player, "Animals") or {}
	local missing = {}
	for uid, animal in animals do
		if not genderConfig.IsValid(animal.Gender) then
			table.insert(missing, uid)
		end
	end
	if #missing == 0 then
		return
	end
	self.DataService:GetValueObject(player, "Animals"):Update(function(saved)
		for _, uid in missing do
			saved[uid].Gender = genderConfig.Roll(random:NextNumber())
		end
	end)
end

-- Every animal they own goes in their Index (and stays there after it's sold).
function AnimalService:discover(player: Player)
	local discovered = self.DataService:GetValue(player, "DiscoveredAnimals")
	local new = {}
	for _, animal in self.DataService:GetValue(player, "Animals") do
		if not discovered[animal.Animal] and self.Config.Animals[animal.Animal] then
			new[animal.Animal] = true
		end
	end
	if next(new) then
		self.DataService:GetValueObject(player, "DiscoveredAnimals"):Update(function(saved)
			for animalId in new do
				saved[animalId] = true
			end
		end)
	end
end

function AnimalService:countActive(player: Player): number
	local count = 0
	for _, animal in self.DataService:GetValue(player, "Animals") or {} do
		if animal.Active then
			count += 1
		end
	end
	return count
end

-- The animal at its plot size, standing (or swimming) somewhere on their plot. Clients move it and play its
-- animations (it's anchored and the server never touches it again), using the plot's floor in its attributes.
-- From a spot on their plot (an egg, or where they put it out) it starts there and walks off straight away;
-- otherwise it starts somewhere random.
function AnimalService:spawnAnimal(player: Player, uid: string, spot: Vector3?)
	local saved = self.DataService:GetValue(player, "Animals")[uid]
	local plot = self.PlotService:GetPlayerPlot(player)
	local area = plot and PlotArea.Get(plot)
	local template = saved and self.Config.Template(saved.Animal, saved.Mutation)
	if not area or not template then
		warn(`[AnimalService] Can't spawn {saved and saved.Animal}: no plot floor or no ReplicatedStorage.Assets.Animals model`)
		return
	end
	self:despawnAnimal(player, uid)

	local plotConfig = self.Config.Plot
	local weight = saved.Weight or 1
	local animal = cloneAnimal(template, self.Config.PlotScale(saved.Animal, template, weight, saved.BaseWeight), true)
	animal.Name = saved.Animal
	local height = self.Config.GroundHeight(saved.Animal, animal)
	local fromSpot = spot ~= nil and PlotArea.Contains(area, spot)
	-- The whole animal inside the fences: a spot near the edge slides in until it fits (eggs and other animals don't
	-- matter).
	local margin = plotConfig.EdgeMargin + PlotArea.ModelReach(animal:GetExtentsSize())
	local start = if fromSpot
		then PlotArea.Clamp(area, Vector3.new(spot.X, area.Center.Y, spot.Z), margin)
		else PlotArea.RandomPoint(area, margin, random)
	start = Vector3.new(start.X, area.Center.Y + height, start.Z)
	-- Facing the plot's gate (then it wanders off from there); a just-hatched one faces its owner, as its reveal
	-- did, so it takes the reveal's place without turning.
	local facing = PlotArea.GateFacing(plot)
	local character = self.FaceOwner[uid] and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local look = if root then (root.Position - start) * Vector3.new(1, 0, 1) else Vector3.zero
	if look.Magnitude > 0.05 then
		facing = CFrame.lookAt(Vector3.zero, look)
	end
	animal:PivotTo(CFrame.new(start) * facing)
	animal:SetAttribute("WalkOut", fromSpot)
	animal:SetAttribute("AnimalUid", uid)
	animal:SetAttribute("AnimalId", saved.Animal)
	animal:SetAttribute("Mutation", self.Config.MutationOf(saved.Mutation))
	animal:SetAttribute("Gender", saved.Gender) -- what hovering it shows (GenderHoverController)
	animal:SetAttribute("Weight", weight)
	animal:SetAttribute("BaseWeight", saved.BaseWeight) -- its size before feeding, if it's been fed (its $/s counts from it)
	animal:SetAttribute("Fullness", feedingConfig.Fullness(saved)) -- how fed it is (FeedingService), 0 to 1
	animal:SetAttribute("GroundHeight", height)
	animal:SetAttribute("AreaCenter", area.Center)
	animal:SetAttribute("AreaHalf", area.Half)
	animal.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	self:addSound(animal)
	animal:AddTag("PlotAnimal")
	animal:AddTag(animalAnimationsConfig.Tag)

	local folder = plot:FindFirstChild("Animals")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Animals"
		folder.Parent = plot
	end
	animal.Parent = folder
	self.Models[player] = self.Models[player] or {}
	self.Models[player][uid] = animal
	self:updateIncome(player)
end

-- Its sound (animalEffectsConfig.PlotSound, if it has one), looping from a random point so animals side by side
-- aren't in sync.
function AnimalService:addSound(animal: Model)
	local settings = animalEffectsConfig.PlotSound
	local root = animal.PrimaryPart or animal:FindFirstChildWhichIsA("BasePart", true)
	if not root or not settings.Id or settings.Id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "AnimalSound"
	sound.SoundId = settings.Id
	sound.Volume = settings.Volume
	sound.Looped = true
	sound.RollOffMode = Enum.RollOffMode.Linear
	sound.RollOffMinDistance = settings.FullVolumeDistance
	sound.RollOffMaxDistance = settings.MaxDistance
	sound.Parent = root
	sound.TimePosition = random:NextNumber(0, 2)
	sound:Play()
end

function AnimalService:despawnAnimal(player: Player, uid: string)
	local models = self.Models[player]
	if models and models[uid] then
		models[uid]:Destroy()
		models[uid] = nil
	end
	self:updateIncome(player)
end

-- Animals that aren't out on the plot are tools in their hotbar (one per animal, the animal itself in their
-- hand); using one puts it back out on the plot (AnimalController asks SetActive).
function AnimalService:syncTools(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local animals = self.DataService:GetProfile(player) and self.DataService:GetValue(player, "Animals")
	if not backpack or not animals then
		return
	end

	local tools = {}
	for _, container in { backpack, player.Character } do
		for _, tool in if container then container:GetChildren() else {} do
			if tool:IsA("Tool") and tool:GetAttribute("AnimalUid") then
				local uid = tool:GetAttribute("AnimalUid")
				if animals[uid] and not animals[uid].Active then
					tools[uid] = tool
				else
					tool:Destroy()
				end
			end
		end
	end

	for uid, animal in animals do
		local config = self.Config.Animals[animal.Animal]
		if not animal.Active and not tools[uid] and config and not self.HeldTools[uid] then
			local tool = self:makeTool(uid, animal)
			if tool then
				tool.Parent = backpack
			end
		end
	end
end

-- The animal shrunk into a tool: its mesh is the Handle (its bones, animator and the rest come along), held by
-- its bottom and facing the way you do.
function AnimalService:makeTool(uid: string, saved): Tool?
	local animalId, weight = saved.Animal, saved.Weight or 1
	local config = self.Config.Animals[animalId]
	local template = self.Config.Template(animalId, saved.Mutation)
	if not template or not template.PrimaryPart then
		return nil
	end
	local animal = cloneAnimal(template, self.Config.PlotScale(animalId, template, weight, saved.BaseWeight) * self.Config.ToolScale, false)
	local handle = animal.PrimaryPart

	local name = self.Config.DisplayName(animalId, saved.Mutation)
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false
	-- The hand holds it at the bottom middle of its box, turned the way the model faces.
	local boxCFrame, boxSize = animal:GetBoundingBox()
	local bottom = boxCFrame.Position - Vector3.new(0, boxSize.Y / 2 + self.Config.HoldGap, 0)
	tool.Grip = handle.CFrame:ToObjectSpace(CFrame.new(bottom) * animal:GetPivot().Rotation)
	-- Shown when hovering its hotbar slot.
	tool.ToolTip = `{name} · {config.Rarity} · {self.Config.WeightText(animalId, weight)}`
	tool:SetAttribute("AnimalUid", uid)
	tool:SetAttribute("AnimalId", animalId) -- the hotbar shows its $/s and weight from these
	tool:SetAttribute("Mutation", self.Config.MutationOf(saved.Mutation))
	tool:SetAttribute("Gender", saved.Gender)
	tool:SetAttribute("Weight", weight)
	tool:SetAttribute("BaseWeight", saved.BaseWeight) -- its size before feeding, if it's been fed (its $/s counts from it)
	tool:SetAttribute("Fullness", feedingConfig.Fullness(saved)) -- how fed it is, 0 to 1 (the hotbar shows it)
	handle.Name = "Handle"
	for _, child in animal:GetChildren() do
		child.Parent = tool
	end
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") then
			part.Massless = true
		end
	end
	tool:AddTag(animalAnimationsConfig.Tag) -- plays its idle in your hand
	animal:Destroy()
	return tool
end

-- The plot overhead's $/s.
function AnimalService:updateIncome(player: Player)
	local plot = self.PlotService:GetPlayerPlot(player)
	local overhead = plot and plot:FindFirstChild("OverheadUI")
	local label = overhead and overhead:FindFirstChild("CashPerSecond", true)
	if label and label:IsA("TextLabel") and self.DataService:GetProfile(player) then
		label.Text = `${NumberShortner(self:GetCashPerSecond(player))}/s`
	end
end

function AnimalService:loadPlot(player: Player)
	for uid, animal in self.DataService:GetValue(player, "Animals") or {} do
		if animal.Active and self.Config.Animals[animal.Animal] then
			self:spawnAnimal(player, uid)
		end
	end
	self:updateIncome(player)
	if self.Config.CashButton.Enabled then
		self:updateCashButton(player)
	else
		self:payStoredCash(player)
	end
end

function AnimalService:unloadPlot(player: Player, plot: Model)
	for _, animal in self.Models[player] or {} do
		animal:Destroy()
	end
	self.Models[player] = nil
	self.LastCollect[player] = nil
	local gui = self.CashButtons[plot]
	if gui then
		setCashShown(gui, 0) -- ready for whoever gets the plot next
	end
end

-- LifeCycle
function AnimalService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.PlotService = knit.GetService("PlotService")
	self.CashService = knit.GetService("CashService")

	self.PlayerService = knit.GetService("PlayerService")

	self.PlotService.PlotLoaded:Connect(function(player: Player)
		self:discover(player)
		self:assignGenders(player) -- before they're put out, which shows it
		self:loadPlot(player)
		self.DataService:GetValueObject(player, "Animals").Changed:Connect(function()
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
function AnimalService:setupCashButton(plot: Model)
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

-- Their animals' earnings into their cash (the HUD's full cash burst: they collected it themselves).
function AnimalService:collect(player: Player)
	local now = os.clock()
	if now - (self.LastCollect[player] or 0) < self.Config.CashButton.Cooldown then
		return
	end
	local stored = self.DataService:GetProfile(player) and self.DataService:GetValueObject(player, "AnimalCash")
	local amount = stored and stored:Get() or 0
	if amount <= 0 then
		return
	end
	self.LastCollect[player] = now
	stored:Set(0)
	self.CashService:ManipulatePlayerCash(player, amount, "Addition", nil, nil, { Type = "Gameplay", Sku = "Animal Income" })
	self:updateCashButton(player)
	local plot = self.PlotService:GetPlayerPlot(player)
	local gui = plot and self.CashButtons[plot]
	if gui then
		self.Client.Collected:FireAll(gui.Parent)
	end
	self.CashCollected:Fire(player, amount)
end

function AnimalService:updateCashButton(player: Player)
	local plot = self.PlotService:GetPlayerPlot(player)
	local gui = plot and self.CashButtons[plot]
	if gui and self.DataService:GetProfile(player) then
		setCashShown(gui, math.floor(self.DataService:GetValue(player, "AnimalCash") or 0))
	end
end

-- Active animals pay out every second onto their cash button, with each animal's share sent to its owner for
-- the "+$5" over it.
function AnimalService:payOut(player: Player)
	local income = self:GetCashPerSecond(player)
	-- Their screen shows shop packs scaled to this (shopConfig.ScaledAmount).
	if player:GetAttribute("CashPerSecond") ~= income then
		player:SetAttribute("CashPerSecond", income)
	end
	-- The most a full absence pays (the Hud.OfflineEarnings banner, OfflineBannerController).
	local offlineMax = offlineConfig.OfflineCash(self:GetCashPerSecond(player, true), offlineConfig.MaxHours * 3600)
	if player:GetAttribute("OfflineCashMax") ~= offlineMax then
		player:SetAttribute("OfflineCashMax", offlineMax)
	end
	if income <= 0 then
		return
	end
	if self.Config.CashButton.Enabled then
		local stored = self.DataService:GetValueObject(player, "AnimalCash")
		stored:Set((stored:Get() or 0) + income)
		self:updateCashButton(player)
	else
		-- Straight into their cash (passive: the HUD just counts it up).
		self.CashService:ManipulatePlayerCash(player, income, "Addition", nil, true, { Type = "Gameplay", Sku = "Animal Income" })
	end

	local animals = self.DataService:GetValue(player, "Animals")
	local earned = {}
	for uid in self.Models[player] do
		local animal = animals[uid]
		if animal and self.Config.Animals[animal.Animal] then
			earned[uid] = self.Config.Income(animal.Animal, animal.Weight, animal.Mutation, animal.BaseWeight)
				* self:IncomeMultiplier(player)
		end
	end
	self.Client.AnimalsEarned:Fire(player, earned)
end

-- With the cash button on standby (animalsConfig.CashButton.Enabled false), each plot's CashButton model is put
-- away in ServerStorage.DisabledCashButtons (renamed after its plot), kept for if it's turned back on.
function AnimalService:storeCashButtons(plots: Instance)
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
function AnimalService:payStoredCash(player: Player)
	local stored = self.DataService:GetValueObject(player, "AnimalCash")
	local amount = stored and stored:Get() or 0
	if amount > 0 then
		stored:Set(0)
		self.CashService:ManipulatePlayerCash(player, amount, "Addition", nil, true, { Type = "Gameplay", Sku = "Animal Income" })
	end
end

function AnimalService:KnitStart()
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

return AnimalService
