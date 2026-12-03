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
local mysteryEggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.mysteryEggsConfig)
local testingConfig = require(ReplicatedStorage.src.GameConfiguration.General.testingConfig)

-- Helper Functions
-- Where a mutation sits in animalsConfig.MutationOrder (higher is better).
local function mutationRank(mutation: string?): number
	return table.find(animalsConfig.MutationOrder, animalsConfig.MutationOf(mutation)) or 1
end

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
		Notify = knit.CreateSignal(), -- (notificationData) to the player
		EggTurned = knit.CreateSignal(), -- (egg part, mutation) to everyone: an event turned it as it was placed (its burst)
	},
	Config = eggsConfig,
	PlacedParts = {}, -- [player]: { [uid]: the egg on their plot }
	SkipTargets = {}, -- [player]: the egg uid they're about to buy a skip for
})

-- Client Exposed Methods
function EggService.Client:PlaceEgg(player: Player, eggId: string, position: Vector3, weight: number?)
	return self.Server:PlaceEgg(player, eggId, position, weight)
end

function EggService.Client:Hatch(player: Player, uid: string)
	return self.Server:Hatch(player, uid)
end

-- A Skip they're owed (SkipCredits), used on one of their growing eggs of that rarity.
function EggService.Client:UseSkipCredit(player: Player, uid: string)
	return self.Server:UseSkipCredit(player, uid)
end

-- A Grow All they're owed.
function EggService.Client:UseGrowAllCredit(player: Player)
	return self.Server:UseGrowAllCredit(player)
end

-- Which egg their next Skip purchase is for (a product can't carry it, so the screen says just before prompting).
function EggService.Client:SetSkipTarget(player: Player, uid: string)
	if typeof(uid) == "string" then
		self.Server.SkipTargets[player] = uid
	end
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
		local egg = self.Config.Eggs[eggId]
		-- A mystery egg is always a normal size: its animal's is rolled when it hatches.
		table.insert(held, if egg.Mystery then 1 else weight or animalsConfig.RollWeight(egg.Animal))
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
	-- The room it needs: its thinnest side as you see it (eggsConfig.Footprint: wings and tails don't count).
	local width = self.Config.Footprint(eggId, weight)

	local placed = self.DataService:GetValue(player, "PlacedEggs")
	local count = 0
	for _ in placed do
		count += 1
	end
	if count >= self.Config.MaxPlacedFor(player) then
		return notify(`Max {notificationConfig.Highlight(`{self.Config.MaxPlacedFor(player)} Eggs`)} Growing!`, false)
	end

	-- On their plot (near the fence it stops at the edge, so its width stays inside), and clear of the other eggs (by
	-- their widths; animals don't count).
	local spot = Vector3.new(position.X, area.Center.Y + self.Config.Size.Y / 2, position.Z)
	if not PlotArea.Contains(area, spot) then
		return notify(`Place It On {notificationConfig.Highlight("Your Plot")}!`, false)
	end
	spot = PlotArea.Clamp(area, spot, self.Config.EdgeMargin + width / 2)
	for _, part in self.PlacedParts[player] or {} do
		local apart = ((part.Position - spot) * Vector3.new(1, 0, 1)).Magnitude
		local otherId = part:GetAttribute("EggId")
		local other = if typeof(otherId) == "string"
			then self.Config.Footprint(otherId, part:GetAttribute("Weight") :: number?)
			else part.Size.X
		if apart < (other + width) / 2 + self.Config.Spacing then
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
		Session = knit.GetService("MetricsService"):EggPlaced(player, eggId, weight), -- its Egg Loop funnel (nil: not one being followed)
	}
	-- Their tutorial egg grows in moments (tutorialConfig.TutorialGrowTime).
	if self.TutorialService:GetGoal(player) == "PlaceEgg" then
		local growTime = self.Config.GrowTimeFor(eggId, weight, player)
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
	if os.time() < data.PlacedAt + self.Config.GrowTimeFor(data.Egg, data.Weight, player) then
		return notify(`Egg Not {notificationConfig.Highlight("Ready")} Yet!`, false)
	end
	local egg = self.Config.Eggs[data.Egg]
	-- A mystery egg is the random roll, so not for anyone Roblox says can't have those (or before it's said): it waits.
	if egg.Mystery and player:GetAttribute("PaidRandomItemsRestricted") ~= false then
		return notify(`Mystery Eggs {notificationConfig.Bad("Unavailable")}!`, false)
	end

	-- What's in it: a mystery egg's is decided here, not a moment sooner.
	local hatched = if egg.Mystery
		then self:rollMystery(player, egg.Mystery)
		else { Animal = egg.Animal, Mutation = egg.Mutation, Weight = data.Weight }
	-- An event turned it (EventService): it hatches as that mutation, unless what it rolled is better.
	if data.EventMutation and mutationRank(data.EventMutation) > mutationRank(hatched.Mutation) then
		hatched.Mutation = data.EventMutation
	end
	local resultId = self.Config.EggId(hatched.Animal, hatched.Mutation)
	if egg.Mystery then
		-- Saved now, but out of sight (their animals, the Index, the message) until the roll has landed.
		self.DataService:GetValueObject(player, "PendingHatches"):Update(function(pending)
			pending[uid] = hatched
		end)
	end
	-- What comes out, for the reveal on every screen (a mystery egg's roll, or the mutation an event turned it).
	part:SetAttribute("Result", resultId)
	part:SetAttribute("ResultWeight", hatched.Weight)

	-- The animal is theirs straight away (saved even if they leave mid-hatch); the clients rock the egg, burst
	-- it, and show the animal rising out and flying to them; its tool shows up as it arrives.
	part:SetAttribute("Hatching", true)
	knit.GetService("MetricsService"):EggHatched(player, data.Session)
	task.spawn(knit.GetService("BadgeService").Award, knit.GetService("BadgeService"), player, "FirstHatch")
	self.DataService:GetValueObject(player, "PlacedEggs"):Update(function(eggs)
		eggs[uid] = nil
	end)
	-- Once the reveal's over it lands where its egg was, out on their plot (in their backpack if the plot's full).
	local position, landsIn = part.Position, self.Config.RevealDuration(data.Egg)
	if egg.Mystery then
		task.delay(landsIn, function()
			self:landPending(player, uid, position)
		end)
	else
		self.AnimalService:GiveAnimal(player, hatched.Animal, landsIn, hatched.Weight, hatched.Mutation, position)
	end
	task.delay(self.Config.HatchTime, function()
		local parts = self.PlacedParts[player]
		if parts then
			parts[uid] = nil
		end
		part:Destroy()
	end)
	task.delay(self.Config.HatchTime + self.Config.RollTime(data.Egg), function()
		if player.Parent == Players then
			self.Client.Hatched:Fire(player, resultId, hatched.Animal)
		end
	end)
	return { Status = true }
end

-- What a mystery egg hatches: its animal by the pack's odds (with their pity), then its mutation and size.
function EggService:rollMystery(player: Player, packId: string): { Animal: string, Mutation: string, Weight: number }
	local pity = mysteryEggsConfig.Packs[packId].Pity
	local count = if pity then self.DataService:GetValueObject(player, pity.DataKey) else nil
	local misses = if count then count:Get() or 0 else 0
	local odds = {}
	for _, entry in mysteryEggsConfig.Odds(packId, misses) do
		if entry.Chance > 0 then
			odds[entry.Animal] = entry.Chance
		end
	end
	local animalId = self.Config.Roll(odds)
	local hatched = { Animal = animalId, Mutation = animalsConfig.RollMutation(), Weight = animalsConfig.RollWeight(animalId) }
	if count then
		count:Set(if pity.Lucky[animalId] then 0 else misses + 1)
	end
	return hatched
end

-- A mystery hatch's animal becomes theirs (once only). position: where it lands; none = into their backpack.
function EggService:landPending(player: Player, uid: string, position: Vector3?)
	if player.Parent ~= Players or not self.DataService:GetProfile(player) then
		return -- still saved: they get it when they're back (loadPlot)
	end
	local value = self.DataService:GetValueObject(player, "PendingHatches")
	local hatched = (value:Get() or {})[uid]
	if not hatched then
		return
	end
	value:Update(function(pending)
		pending[uid] = nil
	end)
	if animalsConfig.Animals[hatched.Animal] then
		self.AnimalService:GiveAnimal(player, hatched.Animal, 0, hatched.Weight, hatched.Mutation, position)
	end
end

-- Every growing egg finishes now (the Grow All product).
function EggService:GrowAll(player: Player)
	local now = os.time()
	self.DataService:GetValueObject(player, "PlacedEggs"):Update(function(eggs)
		for _, egg in eggs do
			egg.PlacedAt = math.min(egg.PlacedAt, now - self.Config.GrowTimeFor(egg.Egg, egg.Weight, player))
		end
	end)
	for uid, egg in self.DataService:GetValue(player, "PlacedEggs") do
		local part = self.PlacedParts[player] and self.PlacedParts[player][uid]
		if part then
			part:SetAttribute("ReadyAt", egg.PlacedAt + self.Config.GrowTimeFor(egg.Egg, egg.Weight, player))
		end
	end
end

-- One growing egg finishes now and hatches straight away (a Skip product). Returns whether it did.
function EggService:Skip(player: Player, uid: string): boolean
	local placed = self.DataService:GetValue(player, "PlacedEggs")
	local data = placed and placed[uid]
	if not data then
		return false
	end
	local now = os.time()
	self.DataService:GetValueObject(player, "PlacedEggs"):Update(function(eggs)
		local egg = eggs[uid]
		if egg then
			-- A second to spare, so rounding can't leave Hatch a hair short of ready.
			egg.PlacedAt = math.min(egg.PlacedAt, now - self.Config.GrowTimeFor(egg.Egg, egg.Weight, player) - 1)
		end
	end)
	local part = self.PlacedParts[player] and self.PlacedParts[player][uid]
	if part then
		part:SetAttribute("ReadyAt", now)
	end
	self:Hatch(player, uid)
	return true
end

-- Whether this placed egg is still growing.
function EggService:isGrowing(player: Player, data): boolean
	return os.time() < data.PlacedAt + self.Config.GrowTimeFor(data.Egg, data.Weight, player)
end

function EggService:anyGrowing(player: Player): boolean
	for _, data in self.DataService:GetValue(player, "PlacedEggs") or {} do
		if self.Config.Eggs[data.Egg] and self:isGrowing(player, data) then
			return true
		end
	end
	return false
end

-- A paid Skip (key = its rarity) or Grow All (key = "All"). It only ever does what was bought: if there's nothing
-- left for it to do (the egg finished while they paid), they get it back as a free one (SkipCredits), never nothing
-- and never some other egg.
function EggService:boughtSkip(player: Player, rarity: string)
	local uid = self.SkipTargets[player]
	self.SkipTargets[player] = nil
	local data = uid and (self.DataService:GetValue(player, "PlacedEggs") or {})[uid]
	local egg = data and self.Config.Eggs[data.Egg]
	local theirs = egg ~= nil and self.Config.SkipKey(data.Egg) == rarity
	if theirs and self:isGrowing(player, data) then
		self:Skip(player, uid)
		return
	end
	self:addSkipCredit(player, rarity)
	if theirs then
		self:Hatch(player, uid) -- it's ready: hatch it as well, that's what they wanted
	end
end

function EggService:addSkipCredit(player: Player, key: string)
	self.DataService:GetValueObject(player, "SkipCredits"):Update(function(credits)
		credits[key] = (credits[key] or 0) + 1
	end)
	local what = if key == "All" then "Grow All" else `{key} Skip`
	self.Client.Notify:Fire(player, notificationConfig.Make(`Saved: {notificationConfig.Good(`Free {what}`)}!`, "Accept"))
end

-- Takes one of their credits. Returns whether they had one.
function EggService:takeSkipCredit(player: Player, key: string): boolean
	local value = self.DataService:GetValueObject(player, "SkipCredits")
	if (value:Get()[key] or 0) <= 0 then
		return false
	end
	value:Update(function(credits)
		credits[key] -= 1
	end)
	return true
end

function EggService:UseSkipCredit(player: Player, uid: string)
	if typeof(uid) ~= "string" or not self.DataService:GetProfile(player) then
		return { Status = false }
	end
	local data = (self.DataService:GetValue(player, "PlacedEggs") or {})[uid]
	local egg = data and self.Config.Eggs[data.Egg]
	if not egg or not self:isGrowing(player, data) or not self:takeSkipCredit(player, self.Config.SkipKey(data.Egg)) then
		return { Status = false }
	end
	self:Skip(player, uid)
	return { Status = true }
end

function EggService:UseGrowAllCredit(player: Player)
	if not self.DataService:GetProfile(player) or not self:anyGrowing(player) or not self:takeSkipCredit(player, "All") then
		return { Status = false }
	end
	self:GrowAll(player)
	return { Status = true }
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
	part:SetAttribute("EggName", if egg.Mystery then `{egg.Name} Egg` else egg.Name)
	part:SetAttribute("OwnerUserId", player.UserId)
	part:SetAttribute("ReadyAt", data.PlacedAt + self.Config.GrowTimeFor(data.Egg, weight, player))
	part:SetAttribute("EventMutation", data.EventMutation) -- (an event turned it: it hatches as this; EventService)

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
			local result = self:Hatch(player, uid)
			if not result.Status and result.NotificationData then
				self.Client.Notify:Fire(player, result.NotificationData)
			end
		end
	end)

	-- While it grows: "Hatch Now / Skip" (the owner's screen opens the purchase: EggController).
	local skip = self.Config.SkipFor(data.Egg)
	if skip then
		local skipPrompt = Instance.new("ProximityPrompt")
		skipPrompt.Name = "SkipPrompt"
		skipPrompt.ObjectText = "Hatch Now"
		skipPrompt.ActionText = "Skip" -- each player's screen adds their price (EggController)
		skipPrompt.HoldDuration = 0
		skipPrompt.MaxActivationDistance = prompt.MaxActivationDistance
		skipPrompt.RequiresLineOfSight = false
		skipPrompt.Enabled = false -- on while it's growing (updatePrompts)
		skipPrompt:SetAttribute("EggUid", uid)
		skipPrompt.Parent = spot
	end

	part:AddTag("PlacedEgg")
	part.Parent = self:getFolder(plot, "PlacedEggs")
	self.PlacedParts[player] = self.PlacedParts[player] or {}
	self.PlacedParts[player][uid] = part
	return part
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
			tool.ToolTip = `{egg.Name} Egg · {egg.Rarity} · {self.Config.WeightText(eggId, weight)}`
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

-- Turns on each egg's Hatch prompt as it finishes growing (and its Skip prompt off).
function EggService:updatePrompts()
	local now = workspace:GetServerTimeNow()
	for _, parts in self.PlacedParts do
		for _, part in parts do
			local spot = part:FindFirstChild("PromptSpot")
			if not spot then
				continue
			end
			local hatching = part:GetAttribute("Hatching") == true
			local ready = now >= part:GetAttribute("ReadyAt")
			for _, prompt in spot:GetChildren() do
				if prompt:IsA("ProximityPrompt") then
					prompt.Enabled = not hatching and (if prompt.Name == "SkipPrompt" then not ready else ready)
				end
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

	-- Mystery eggs they left in the middle of.
	local waiting = {}
	for uid in self.DataService:GetValue(player, "PendingHatches") or {} do
		table.insert(waiting, uid)
	end
	for _, uid in waiting do
		self:landPending(player, uid)
	end
end

function EggService:unloadPlot(player: Player)
	for _, part in self.PlacedParts[player] or {} do
		part:Destroy()
	end
	self.PlacedParts[player] = nil
	self.SkipTargets[player] = nil
end

-- LifeCycle
-- A testing size (testingConfig Weight): a number, a { Min, Max } range picked from each time, or nil (rolled).
local function testWeight(setting, animalId: string?): number?
	if typeof(setting) == "table" then
		return Random.new():NextNumber(setting.Min or 1, setting.Max or setting.Min or 1)
	elseif typeof(setting) == "number" then
		return setting
	end
	return if animalId then animalsConfig.RollWeight(animalId) else nil
end

-- Testing (testingConfig.EggOnJoin): an egg every time they join.
function EggService:giveTestEgg(player: Player)
	local settings = testingConfig.EggOnJoin
	if not settings.Enabled or (settings.StudioOnly and not RunService:IsStudio()) then
		return
	end
	if settings.Egg == "Mix" then
		-- That many different kinds, picked at random (round again if there are fewer kinds than that).
		local kinds = {}
		for eggId in self.Config.Eggs do
			table.insert(kinds, eggId)
		end
		local shuffle = Random.new()
		for i = #kinds, 2, -1 do
			local j = shuffle:NextInteger(1, i)
			kinds[i], kinds[j] = kinds[j], kinds[i]
		end
		for i = 1, settings.Amount or 1 do
			self:GiveEgg(player, kinds[(i - 1) % #kinds + 1], 1, testWeight(settings.Weight))
		end
		self:syncTools(player)
		return
	end
	if not self.Config.Eggs[settings.Egg] then
		warn(`[EggService] testingConfig.EggOnJoin: no egg "{settings.Egg}"`)
		return
	end
	for _ = 1, settings.Amount or 1 do
		self:GiveEgg(player, settings.Egg, 1, testWeight(settings.Weight))
	end
	self:syncTools(player)
end

-- Testing (testingConfig.AnimalsOnJoin): that many different animals (kind and mutation) every time they join.
function EggService:giveTestAnimals(player: Player)
	local settings = testingConfig.AnimalsOnJoin
	if not settings or not settings.Enabled or (settings.StudioOnly and not RunService:IsStudio()) then
		return
	end
	if settings.EveryAnimal then
		local ids = {}
		for animalId in animalsConfig.Animals do
			table.insert(ids, animalId)
		end
		table.sort(ids)
		for _, animalId in ids do
			local mutation = if settings.Mutation == "Random" then animalsConfig.RollMutation() else settings.Mutation
			self.AnimalService:GiveAnimal(player, animalId, nil, testWeight(settings.Weight, animalId), mutation)
		end
		self.AnimalService:syncTools(player)
		return
	end
	local kinds = {}
	for _, egg in self.Config.Eggs do
		if egg.Animal then
			table.insert(kinds, egg)
		end
	end
	local shuffle = Random.new()
	for i = #kinds, 2, -1 do
		local j = shuffle:NextInteger(1, i)
		kinds[i], kinds[j] = kinds[j], kinds[i]
	end
	for i = 1, settings.Amount or 1 do
		local kind = kinds[(i - 1) % #kinds + 1]
		self.AnimalService:GiveAnimal(player, kind.Animal, nil, testWeight(settings.Weight, kind.Animal), kind.Mutation)
	end
	self.AnimalService:syncTools(player)
end

function EggService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.PlotService = knit.GetService("PlotService")
	self.PlayerService = knit.GetService("PlayerService")
	self.AnimalService = knit.GetService("AnimalService")
	self.TutorialService = knit.GetService("TutorialService")

	self.PlotService.PlotLoaded:Connect(function(player: Player, plot: Model)
		self:loadPlot(player, plot)
		self.DataService:GetValueObject(player, "Eggs").Changed:Connect(function()
			self:syncTools(player)
		end)
		self:giveTestEgg(player)
		self:giveTestAnimals(player)
	end)
	self.PlotService.PlotUnloaded:Connect(function(player: Player)
		self:unloadPlot(player)
	end)
	self.PlayerService.CharacterAdded:Connect(function(player: Player)
		self:syncTools(player)
	end)
end

-- An EggGrowth event (EventService): every growing egg on every plot grows multiplier times as fast for these seconds (its
-- PlacedAt moves back by the extra; never past ready), so its timer runs that much faster.
function EggService:GrowFaster(seconds: number, multiplier: number)
	local extra = seconds * (multiplier - 1)
	if extra <= 0 then
		return
	end
	local now = os.time()
	for player, parts in self.PlacedParts do
		if not self.DataService:GetProfile(player) then
			continue
		end
		local value = self.DataService:GetValueObject(player, "PlacedEggs")
		value:Update(function(eggs)
			for _, egg in eggs do
				local left = egg.PlacedAt + self.Config.GrowTimeFor(egg.Egg, egg.Weight, player) - now
				if left > 0 then
					egg.PlacedAt -= math.min(extra, left)
				end
			end
		end)
		for uid, egg in self.DataService:GetValue(player, "PlacedEggs") or {} do
			local part = parts[uid]
			if part and not part:GetAttribute("Hatching") then
				part:SetAttribute("ReadyAt", egg.PlacedAt + self.Config.GrowTimeFor(egg.Egg, egg.Weight, player))
			end
		end
	end
end

-- Their eggs on their plot, growing or ready (uids), not the ones hatching.
function EggService:PlotEggs(player: Player): { string }
	local eggs = {}
	local parts = self.PlacedParts[player]
	if not parts or not self.DataService:GetProfile(player) then
		return eggs
	end
	for uid in self.DataService:GetValue(player, "PlacedEggs") or {} do
		local part = parts[uid]
		if part and not part:GetAttribute("Hatching") then
			table.insert(eggs, uid)
		end
	end
	return eggs
end

-- An event turned that egg (EventService): it hatches as that mutation (kept, and shown on it with its aura), with
-- a burst for everyone. Not if it's already that or better. Whether it turned.
function EggService:MutateEgg(player: Player, uid: string, mutation: string): boolean
	local data = (self.DataService:GetValue(player, "PlacedEggs") or {})[uid]
	local egg = data and self.Config.Eggs[data.Egg]
	if not egg then
		return false
	end
	if mutationRank(mutation) <= math.max(mutationRank(egg.Mutation), mutationRank(data.EventMutation)) then
		return false
	end
	self.DataService:GetValueObject(player, "PlacedEggs"):Update(function(eggs)
		if eggs[uid] then
			eggs[uid].EventMutation = mutation
		end
	end)
	local part = self.PlacedParts[player] and self.PlacedParts[player][uid]
	if part then
		part:SetAttribute("EventMutation", mutation)
		self.Client.EggTurned:FireAll(part, mutation) -- (its burst, for everyone)
	end
	return true
end

-- Their placed eggs' timers (ReadyAt) again: after buying x2 Growth, the eggs already growing finish sooner.
function EggService:refreshReadyTimes(player: Player)
	if not self.DataService:GetProfile(player) then
		return
	end
	for uid, egg in self.DataService:GetValue(player, "PlacedEggs") or {} do
		local part = self.PlacedParts[player] and self.PlacedParts[player][uid]
		if part then
			part:SetAttribute("ReadyAt", egg.PlacedAt + self.Config.GrowTimeFor(egg.Egg, egg.Weight, player))
		end
	end
end

function EggService:KnitStart()
	task.spawn(function()
		while true do
			self:updatePrompts()
			task.wait(0.5)
		end
	end)
	local function watch(player: Player)
		player:GetAttributeChangedSignal("DoubleGrowth"):Connect(function()
			self:refreshReadyTimes(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return EggService
