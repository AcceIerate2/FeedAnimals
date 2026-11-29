-- Roblox Services
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.analyticsConfig)
local plotUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.plotUpgradeConfig)
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)
local tutorialConfig = require(ReplicatedStorage.src.GameConfiguration.General.tutorialConfig)
local weaponsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.weaponsConfig)

-- Essentials
local isStudio = RunService:IsStudio()
local funnels = config.Funnels

-- Helper Functions
-- Up to three custom fields ("Zone - Forest"), the only ones the dashboard reads.
local function fields(a: string?, b: string?, c: string?)
	local result = {}
	if a then
		result[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = a
	end
	if b then
		result[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = b
	end
	if c then
		result[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = c
	end
	return if next(result) then result else nil
end

local function guid(): string
	return HttpService:GenerateGUID(false)
end

-->
-- Analytics (analyticsConfig): the onboarding funnel (the tutorial) and the 9 repeating funnels, logged to the
-- Creator Dashboard from the server. The services call in here at each step; the few things only a player's screen
-- knows (their device, a panel opening, a Robux prompt and where it came from) come through Client:Report, checked
-- against analyticsConfig first. Every step logs once per session (the dashboard would ignore repeats anyway, but
-- they'd still count against Roblox's rate limit).
local MetricsService = knit.CreateService({
	Name = "MetricsService",
	Client = {},
	Logged = {}, -- [player]: { [funnel|session|step]: true }
	Device = {}, -- [player]: "Phone" / "Tablet" / "PC" / "Console"
	Reports = {}, -- [player]: { Count, Since } (the client report rate limit)
	EggQueue = {}, -- [player]: { [eggId|weight]: { session, ... } } (delivered eggs waiting to be placed)
	BossSessions = {}, -- [boss]: this fight's id
	Fights = {}, -- [player]: { Session, Zone, At } (their last boss kill, for Grabbed Egg)
	Afforded = {}, -- [player]: { [weaponId]: true } (Could Afford logged, not bought yet)
	Prompts = {}, -- [player]: { Session, Id, Source } (their open Robux prompt)
	Welcome = {}, -- [player]: this visit's Welcome Back session
	Watering = {}, -- [player]: { Session, Earned } (their latest sit-down)
	EconomyBatch = {}, -- [player]: { [currency|flow|sku]: entry } (batched economy, logged every BatchSeconds)
	Balances = {}, -- [player]: { [currency]: their latest balance }
})

-- Private Methods
function MetricsService:once(player: Player, key: string): boolean
	local logged = self.Logged[player]
	if not logged then
		logged = {}
		self.Logged[player] = logged
	end
	if logged[key] then
		return false
	end
	logged[key] = true
	return true
end

function MetricsService:has(player: Player, key: string): boolean
	local logged = self.Logged[player]
	return logged ~= nil and logged[key] == true
end

-- One step of a repeating funnel (funnelKey: an analyticsConfig.Funnels key).
function MetricsService:step(player: Player, funnelKey: string, session: string, step: number, custom: { [string]: string }?)
	local funnel = funnels[funnelKey]
	if not config.Enabled or not funnel or player.Parent ~= Players then
		return
	end
	if not self:once(player, `{funnelKey}|{session}|{step}`) then
		return
	end
	local stepName = funnel.Steps[step]
	if isStudio then
		if config.PrintInStudio then
			print(`[Metrics] {player.Name}: {funnel.Name} #{step} {stepName}`, custom or "")
		end
		return
	end
	local ok, err = pcall(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, funnel.Name, session, step, stepName, custom)
	if not ok then
		warn(`[MetricsService] {funnel.Name} step {step}: {err}`)
	end
end

function MetricsService:onboarding(player: Player, step: number, stepName: string, custom: { [string]: string }?)
	if not config.Enabled or player.Parent ~= Players or not self:once(player, `Onboarding|{step}`) then
		return
	end
	if isStudio then
		if config.PrintInStudio then
			print(`[Metrics] {player.Name}: Onboarding #{step} {stepName}`, custom or "")
		end
		return
	end
	local ok, err = pcall(AnalyticsService.LogOnboardingFunnelStepEvent, AnalyticsService, player, step, stepName, custom)
	if not ok then
		warn(`[MetricsService] Onboarding step {step}: {err}`)
	end
end

-- Economy -------------------------------------------------------------------------------------------------------------
function MetricsService:logEconomy(player: Player, entry, balance: number)
	if isStudio then
		if config.PrintInStudio then
			print(`[Metrics] {player.Name}: {entry.Flow.Name} {entry.Amount} {entry.Currency} ({entry.Type} - {entry.Sku}), now {balance}`)
		end
		return
	end
	local ok, err = pcall(
		AnalyticsService.LogEconomyEvent,
		AnalyticsService,
		player,
		entry.Flow,
		entry.Currency,
		entry.Amount,
		math.max(balance, 0),
		entry.Type,
		entry.Sku,
		entry.Fields
	)
	if not ok then
		warn(`[MetricsService] Economy {entry.Currency} {entry.Sku}: {err}`)
	end
end

-- A Cash or Fruits change: change is signed (gained +, spent -), balance is what they have after it.
-- transactionType: an Enum.AnalyticsEconomyTransactionType name ("Gameplay", "Shop", "IAP", "TimedReward").
-- detail: an optional custom field ("Level - 4").
function MetricsService:Economy(
	player: Player,
	currency: string,
	change: number,
	balance: number,
	transactionType: string,
	sku: string,
	detail: string?
)
	local settings = config.Economy
	if not config.Enabled or not settings or not settings.Enabled or player.Parent ~= Players then
		return
	end
	if typeof(change) ~= "number" or change == 0 or change ~= change or math.abs(change) == math.huge then
		return
	end
	local balances = self.Balances[player] or {}
	self.Balances[player] = balances
	balances[currency] = balance

	local flow = if change > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
	if settings.Batched[sku] then
		local batch = self.EconomyBatch[player] or {}
		self.EconomyBatch[player] = batch
		local key = `{currency}|{flow.Name}|{sku}`
		local entry = batch[key]
		if entry then
			entry.Amount += math.abs(change)
		else
			batch[key] = { Currency = currency, Flow = flow, Amount = math.abs(change), Type = transactionType, Sku = sku }
		end
		return
	end
	self:logEconomy(player, {
		Currency = currency,
		Flow = flow,
		Amount = math.abs(change),
		Type = transactionType,
		Sku = sku,
		Fields = fields(detail),
	}, balance)
end

-- Logs a player's batched income and spending (each as one event, with their latest balance).
function MetricsService:flushEconomy(player: Player)
	local batch = self.EconomyBatch[player]
	if not batch then
		return
	end
	self.EconomyBatch[player] = nil
	local balances = self.Balances[player] or {}
	for _, entry in batch do
		self:logEconomy(player, entry, balances[entry.Currency] or 0)
	end
end

-- Onboarding ---------------------------------------------------------------------------------------------------------
-- A player starting the tutorial: step 1, tagged with their device (waits a moment for their screen to say).
function MetricsService:TutorialStarted(player: Player)
	task.spawn(function()
		local waited = 0
		while not self.Device[player] and waited < config.DeviceWait and player.Parent == Players do
			waited += task.wait(0.5)
		end
		self:onboarding(player, 1, "Joined", fields(`Device - {self.Device[player] or "Unknown"}`))
	end)
end

-- They finished tutorialConfig.Steps[index]: onboarding step index + 1.
function MetricsService:TutorialStepDone(player: Player, index: number)
	local step = tutorialConfig.Steps[index]
	if not step then
		return
	end
	self:onboarding(player, index + 1, config.TutorialStepNames[step.Goal] or step.Goal)
end

-- Egg Loop and Boss Fight ---------------------------------------------------------------------------------------------
-- A boss egg grabbed: starts its Egg Loop (returns its session, kept with the carried egg); also their Boss Fight's
-- last step if they just helped kill that zone's boss.
function MetricsService:EggPickedUp(player: Player, eggId: string, zoneName: string?): string
	local session = guid()
	local egg = self.EggService.Config.Eggs[eggId]
	self:step(player, "EggLoop", session, 1, fields(`Rarity - {egg and egg.Rarity or "?"}`, zoneName and `Zone - {zoneName}`))
	local fight = self.Fights[player]
	if fight and fight.Zone == zoneName and os.clock() - fight.At <= config.BossEggWindow then
		self:step(player, "BossFight", fight.Session, 3)
		self.Fights[player] = nil
	end
	return session
end

-- Carried eggs secured in their inventory.
function MetricsService:EggDelivered(player: Player, eggId: string, weight: number, session: string?)
	if not session then
		return
	end
	self:step(player, "EggLoop", session, 2)
	local queue = self.EggQueue[player] or {}
	self.EggQueue[player] = queue
	local key = `{eggId}|{weight}`
	queue[key] = queue[key] or {}
	table.insert(queue[key], session)
end

-- An egg placed on their plot: returns its session (saved with the placed egg) if it's one being followed.
function MetricsService:EggPlaced(player: Player, eggId: string, weight: number): string?
	local queue = self.EggQueue[player]
	local list = queue and queue[`{eggId}|{weight}`]
	local session = list and table.remove(list, 1)
	if session then
		self:step(player, "EggLoop", session, 3)
	end
	return session
end

function MetricsService:EggHatched(player: Player, session: string?)
	if typeof(session) == "string" then
		self:step(player, "EggLoop", session, 4)
	end
end

-- Their first hit on this boss.
function MetricsService:BossHit(player: Player, boss: Model, zoneName: string)
	local fight = self.BossSessions[boss]
	if not fight then
		fight = guid()
		self.BossSessions[boss] = fight
	end
	self:step(player, "BossFight", `{fight}:{player.UserId}`, 1, fields(`Zone - {zoneName}`))
end

function MetricsService:BossKilled(boss: Model, zoneName: string, hitters: { Player })
	local fight = self.BossSessions[boss]
	self.BossSessions[boss] = nil
	if not fight then
		return
	end
	for _, player in hitters do
		local session = `{fight}:{player.UserId}`
		self:step(player, "BossFight", session, 2)
		self.Fights[player] = { Session = session, Zone = zoneName, At = os.clock() }
	end
end

-- Upgrades ----------------------------------------------------------------------------------------------------------
local upgradeFunnels = { Tree = "TreeUpgrade", Plot = "PlotUpgrade" }

-- Their tree or plot reached this level (on join too): the next level's funnel starts.
function MetricsService:reachedLevel(player: Player, kind: string, level: number)
	local maxLevel = if kind == "Tree" then treesConfig.MaxLevel else plotUpgradeConfig.MaxLevel
	if level < maxLevel then
		self:step(player, upgradeFunnels[kind], `{player.UserId}:{kind}:{level + 1}`, 1, fields(`Level - {level + 1}`))
	end
end

-- Their tree or plot upgraded to level, paid with via ("Cash" or "Robux").
function MetricsService:Upgraded(player: Player, kind: string, level: number, via: string)
	local funnel = upgradeFunnels[kind]
	if not funnel then
		return
	end
	self:step(player, funnel, `{player.UserId}:{kind}:{level}`, 3, fields(`Paid - {via}`))
	self:reachedLevel(player, kind, level)
end

-- A weapon bought with via ("Cash" or "Robux"): only followed if they'd been able to afford it this visit.
function MetricsService:WeaponBought(player: Player, weaponId: string, via: string)
	local afforded = self.Afforded[player]
	if afforded and afforded[weaponId] then
		afforded[weaponId] = nil
		self:step(player, "WeaponUnlock", `{player.UserId}:{weaponId}`, 3, fields(`Paid - {via}`))
	end
end

-- What they can afford now: Could Afford for their next tree and plot level and any weapon they don't own.
function MetricsService:checkAffordable(player: Player)
	local cash = self.DataService:GetValue(player, "Cash")
	if typeof(cash) ~= "number" then
		return
	end
	local treeLevel = self.TreeService:GetLevel(player)
	local nextTree = treesConfig.Levels[treeLevel + 1]
	if nextTree and cash >= nextTree.Cost then
		self:step(player, "TreeUpgrade", `{player.UserId}:Tree:{treeLevel + 1}`, 2)
	end
	local plotLevel = self.PlotService:GetPlotLevel(player)
	local nextPlot = plotUpgradeConfig.Levels[plotLevel + 1]
	if nextPlot and cash >= nextPlot.Cost then
		self:step(player, "PlotUpgrade", `{player.UserId}:Plot:{plotLevel + 1}`, 2)
	end
	local afforded = self.Afforded[player] or {}
	self.Afforded[player] = afforded
	for _, weapon in weaponsConfig.Weapons do
		if weapon.Exclusive or typeof(weapon.Price) ~= "number" or weapon.Price <= 0 or afforded[weapon.Id] or cash < weapon.Price
			or self.WeaponService:Owns(player, weapon.Id)
		then
			continue
		end
		if self:has(player, `WeaponUnlock|{player.UserId}:{weapon.Id}|3`) then
			continue
		end
		afforded[weapon.Id] = true
		self:step(player, "WeaponUnlock", `{player.UserId}:{weapon.Id}`, 1, fields(`Weapon - {weapon.Id}`))
	end
end

-- Watering ----------------------------------------------------------------------------------------------------------
function MetricsService:WateringStarted(player: Player)
	local session = guid()
	self.Watering[player] = { Session = session, Earned = false }
	self:step(player, "Watering", session, 1, fields(`Tree Level - {self.TreeService:GetLevel(player)}`))
end

function MetricsService:WateringEarned(player: Player)
	local watering = self.Watering[player]
	if watering and not watering.Earned then
		watering.Earned = true
		self:step(player, "Watering", watering.Session, 2)
	end
end

-- They fed an animal: the last step of their latest watering, if it earned them anything.
function MetricsService:AnimalFed(player: Player)
	local watering = self.Watering[player]
	if watering and watering.Earned then
		self.Watering[player] = nil
		self:step(player, "Watering", watering.Session, 3)
	end
end

-- Free Fruits -------------------------------------------------------------------------------------------------------
function MetricsService:GiftClaimPressed(player: Player)
	self:step(player, "FreeFruits", tostring(player.UserId), 2)
end

function MetricsService:GiftClaimed(player: Player)
	self:step(player, "FreeFruits", tostring(player.UserId), 3)
end

-- Client reports ----------------------------------------------------------------------------------------------------
function MetricsService:welcomeSession(player: Player): string
	local session = self.Welcome[player]
	if not session then
		session = guid()
		self.Welcome[player] = session
	end
	return session
end

function MetricsService:panelOpened(player: Player, panel: string)
	if panel == "Weapon" then
		for weaponId in self.Afforded[player] or {} do
			self:step(player, "WeaponUnlock", `{player.UserId}:{weaponId}`, 2)
		end
	elseif panel == "OfflineEarnings" then
		self:step(player, "WelcomeBack", self:welcomeSession(player), 1)
	elseif panel == "FreeFruits" then
		self:step(player, "FreeFruits", tostring(player.UserId), 1)
	end
end

function MetricsService:productName(kind: string, id: number): string
	local monetization = self.MonetizationService
	local entry = if kind == "GamePass" then monetization.PassIds[id] else monetization.ProductIds[id]
	return if entry and entry.Name then entry.Name else tostring(id)
end

function MetricsService:promptOpened(player: Player, kind: string, id: number, source: string)
	local session = guid()
	self.Prompts[player] = { Session = session, Id = id, Kind = kind, Source = source }
	self:step(player, "RobuxPrompt", session, 1, fields(`Source - {source}`, `Product - {self:productName(kind, id)}`, `Type - {kind}`))
	if source == "OfflineEarnings" then
		self:step(player, "WelcomeBack", self:welcomeSession(player), 2)
	end
end

function MetricsService:promptFinished(player: Player, kind: string, id: number, purchased: boolean)
	local prompt = self.Prompts[player]
	if not prompt or prompt.Id ~= id or prompt.Kind ~= kind then
		return
	end
	self.Prompts[player] = nil
	if purchased then
		self:step(player, "RobuxPrompt", prompt.Session, 2)
		if prompt.Source == "OfflineEarnings" then
			self:step(player, "WelcomeBack", self:welcomeSession(player), 3)
		end
	end
end

-- Client Exposed Methods
-- kind: "Device" (data: a device name), "Panel" (a panel name), "Prompt" ({ Kind, Id, Source }).
function MetricsService.Client:Report(player: Player, kind: any, data: any)
	local server = self.Server
	local now = os.clock()
	local rate = server.Reports[player]
	if not rate or now - rate.Since >= 60 then
		rate = { Count = 0, Since = now }
		server.Reports[player] = rate
	end
	rate.Count += 1
	if rate.Count > config.ReportsPerMinute then
		return
	end
	if kind == "Device" and typeof(data) == "string" and config.Devices[data] then
		server.Device[player] = server.Device[player] or data
	elseif kind == "Panel" and typeof(data) == "string" and config.Panels[data] then
		server:panelOpened(player, data)
	elseif kind == "Prompt" and typeof(data) == "table" then
		local promptKind, id, source = data.Kind, data.Id, data.Source
		if (promptKind == "Product" or promptKind == "GamePass") and typeof(id) == "number" and typeof(source) == "string" then
			server:promptOpened(player, promptKind, id, if config.PromptSources[source] then source else "Other")
		end
	end
end

-- LifeCycle
function MetricsService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.EggService = knit.GetService("EggService")
	self.MonetizationService = knit.GetService("MonetizationService")
	self.PlotService = knit.GetService("PlotService")
	self.TreeService = knit.GetService("TreeService")
	self.WeaponService = knit.GetService("WeaponService")
end

function MetricsService:KnitStart()
	if not config.Enabled then
		return
	end
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, purchased: boolean)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			self:promptFinished(player, "Product", productId, purchased)
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		self:promptFinished(player, "GamePass", passId, purchased)
	end)

	-- Each player's tree and plot level as they come in (the next levels' funnels start).
	self.PlotService.PlotLoaded:Connect(function(player: Player)
		self:reachedLevel(player, "Tree", self.TreeService:GetLevel(player))
		self:reachedLevel(player, "Plot", self.PlotService:GetPlotLevel(player))
	end)

	task.spawn(function()
		while true do
			task.wait(config.AffordCheckInterval)
			for _, player in Players:GetPlayers() do
				if self.DataService:GetProfile(player) then
					local ok, err = pcall(self.checkAffordable, self, player)
					if not ok then
						warn(`[MetricsService] {err}`)
					end
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(config.Economy.BatchSeconds)
			for player in self.EconomyBatch do
				self:flushEconomy(player)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		self:flushEconomy(player)
		for _, map in { self.Logged, self.Device, self.Reports, self.EggQueue, self.Fights, self.Afforded, self.Prompts, self.Welcome, self.Watering, self.EconomyBatch, self.Balances } do
			map[player] = nil
		end
	end)
end

return MetricsService
