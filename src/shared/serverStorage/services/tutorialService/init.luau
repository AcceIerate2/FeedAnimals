-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)
local tutorialConfig = require(ReplicatedStorage.src.GameConfiguration.General.tutorialConfig)

-- Helper Functions
local function hasAny(dictionary): boolean
	return typeof(dictionary) == "table" and next(dictionary) ~= nil
end

-->
-- The new-player tutorial (tutorialConfig): which step each player is on (saved as TutorialStep / TutorialDone),
-- moving them on as they reach each step's goal, and what's free for them on their step.
-- TutorialController shows the guide, the objective, the beam and the highlights.
local TutorialService = knit.CreateService({
	Name = "TutorialService",
	Client = {},
	Config = tutorialConfig,
	Loaded = {}, -- [player]: true once their tutorial state is set up
})

-- Client Exposed Methods
function TutorialService.Client:Skip(player: Player)
	self.Server:finish(player)
end

-- Public Methods
function TutorialService:GetStepIndex(player: Player): number
	local index = self.DataService:GetValue(player, "TutorialStep")
	return if typeof(index) == "number" then index else 1
end

-- Their current step, or nil once they're done (or before their data's in).
function TutorialService:GetStep(player: Player)
	if not self.Loaded[player] or self.DataService:GetValue(player, "TutorialDone") then
		return nil
	end
	return self.Config.Steps[self:GetStepIndex(player)]
end

function TutorialService:GetGoal(player: Player): string?
	local step = self:GetStep(player)
	return step and step.Goal
end

-- Whether this ("Tree", "Stat:Damage", "Weapon:WoodenClub") costs them nothing right now.
function TutorialService:IsFree(player: Player, what: string): boolean
	local step = self:GetStep(player)
	return step ~= nil and step.Free == what
end

-- While they're on a Feed step with FillWith: that many Fruits fill an animal right up (FeedingService), over about
-- FeedSeconds if it says; else nil.
function TutorialService:FeedFill(player: Player): (number?, number?)
	local step = self:GetStep(player)
	if step and step.Goal == "Feed" then
		return step.FillWith, step.FeedSeconds
	end
	return nil, nil
end

-- Private Methods
function TutorialService:advance(player: Player)
	knit.GetService("MetricsService"):TutorialStepDone(player, self:GetStepIndex(player))
	local nextIndex = self:GetStepIndex(player) + 1
	if nextIndex > #self.Config.Steps then
		self:finish(player)
		return
	end
	self.DataService:GetValueObject(player, "TutorialStep"):Set(nextIndex)
end

function TutorialService:finish(player: Player)
	if not self.DataService:GetProfile(player) then
		return
	end
	self.DataService:GetValueObject(player, "TutorialDone"):Set(true)
end

-- Whether they've reached their step's goal.
function TutorialService:reached(player: Player, step): boolean
	local data = function(key)
		return self.DataService:GetValue(player, key)
	end
	local goal = step.Goal
	-- Later goals count for earlier ones, so they can't get stuck a step behind.
	local hasAnimal = hasAny(data("Animals"))
	local hasPlaced = hasAny(data("PlacedEggs"))
	if goal == "PickUpEgg" then
		return self.CarryService:GetCarried(player) > 0 or hasAny(data("Eggs")) or hasPlaced or hasAnimal
	elseif goal == "BringHome" then
		return hasAny(data("Eggs")) or hasPlaced or hasAnimal
	elseif goal == "PlaceEgg" then
		return hasPlaced or hasAnimal
	elseif goal == "HatchEgg" then
		-- Out on the plot: a hatched animal lands there once its reveal's over.
		for _, animal in data("Animals") or {} do
			if animal.Active then
				return true
			end
		end
		return false
	elseif goal == "Water" then
		return self.TreeService:GetFruits(player) >= (step.Amount or 1)
	elseif goal == "Feed" then
		-- With FillWith, one has to be fully fed; otherwise any bite counts.
		for _, animal in data("Animals") or {} do
			if if step.FillWith then feedingConfig.Fullness(animal) >= 1 else (animal.Fed or 0) > 0 then
				return true
			end
		end
		return false
	elseif goal == "UpgradeTree" then
		return self.TreeService:GetLevel(player) >= (step.Level or 2)
	elseif goal == "UpgradeStat" then
		return self.StatUpgradeService:GetLevel(player, step.Stat) >= (step.Level or 2)
	elseif goal == "BuyWeapon" then
		return self.WeaponService:Owns(player, step.Weapon)
	end
	return false -- KillBoss (onBossKilled), CollectCash (onCashCollected)
end

function TutorialService:check()
	for player in self.Loaded do
		local step = self:GetStep(player)
		if step and self:reached(player, step) then
			self:advance(player)
		end
	end
end

-- They collected their cash button: that's the CollectCash goal.
function TutorialService:onCashCollected(player: Player)
	local step = self:GetStep(player)
	if step and step.Goal == "CollectCash" then
		self:advance(player)
	end
end

-- It counts for everyone who hit it, and for anyone on this step standing in its zone when it died: in a busy server
-- stronger players kill the first boss in a hit or two, and a new player who never got their swing in would be stuck
-- on "defeat the boss" (they can still grab its eggs, the next step).
function TutorialService:onBossKilled(zone, hitters: { Player })
	local credited = {}
	for _, player in hitters do
		credited[player] = true
	end
	local carryService = knit.GetService("CarryService")
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local inZone = root and carryService:zoneAt(root.Position)
		if inZone and inZone.Zone == zone.Zone then
			credited[player] = true
		end
	end
	for player in credited do
		local step = self:GetStep(player)
		if step and step.Goal == "KillBoss" and (step.Zone == nil or step.Zone == zone.Zone) then
			self:advance(player)
		end
	end
end

-- Their tutorial when they join: off, skipped for old saves, or (in Studio, RestartInStudio) from the top.
function TutorialService:load(player: Player)
	if self.Loaded[player] then
		return
	end
	local restart = self.Config.Enabled and self.Config.RestartInStudio and RunService:IsStudio()
	local oldSave = self.Config.SkipIfHasAnimals
		and not self.DataService:GetValue(player, "TutorialDone")
		and self:GetStepIndex(player) == 1
		and hasAny(self.DataService:GetValue(player, "Animals"))
	if restart then
		self.DataService:GetValueObject(player, "TutorialStep"):Set(1)
		self.DataService:GetValueObject(player, "TutorialDone"):Set(false)
	elseif not self.Config.Enabled or oldSave then
		self:finish(player)
	end
	self.Loaded[player] = true
	if not self.DataService:GetValue(player, "TutorialDone") and self:GetStepIndex(player) == 1 then
		knit.GetService("MetricsService"):TutorialStarted(player) -- the onboarding funnel's first step
	end
end

-- LifeCycle
function TutorialService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.PlotService = knit.GetService("PlotService")
	self.BossService = knit.GetService("BossService")
	self.CarryService = knit.GetService("CarryService")
	self.TreeService = knit.GetService("TreeService")
	self.StatUpgradeService = knit.GetService("StatUpgradeService")
	self.WeaponService = knit.GetService("WeaponService")

	self.PlotService.PlotLoaded:Connect(function(player: Player)
		self:load(player)
	end)
	self.BossService.BossKilled:Connect(function(zone, hitters)
		self:onBossKilled(zone, hitters)
	end)
	knit.GetService("AnimalService").CashCollected:Connect(function(player: Player)
		self:onCashCollected(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self.Loaded[player] = nil
	end)
end

function TutorialService:KnitStart()
	task.spawn(function()
		while true do
			task.wait(self.Config.CheckInterval)
			self:check()
		end
	end)
end

return TutorialService
