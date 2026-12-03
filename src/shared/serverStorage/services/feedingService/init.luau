-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)

-- Config
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)

-- Helper Functions
local notification = notificationConfig.Make

local function rarityOf(saved): string?
	local animal = animalsConfig.Animals[saved.Animal]
	return animal and animal.Rarity
end

-->
-- Feeding an animal on your plot (feedingConfig): Start begins it and it carries on by itself, a bite every
-- Interval seconds (your Fruits down, its Fed and size up: AnimalService:SetWeight), until you run out of Fruits,
-- Stop, leave your plot, it's put away, or it's fully fed.
-- Everyone sees it: the animal's FeedingBy attribute (your UserId) makes it follow you and its Bites attribute
-- ticks up each bite (AnimalController chomps); your FeedingUid attribute holds out your fruit (AnimalController).
local FeedingService = knit.CreateService({
	Name = "FeedingService",
	Client = {
		Stopped = knit.CreateSignal(), -- (notificationData?) to the feeder when it ends by itself
	},
	Config = feedingConfig,
	Sessions = {}, -- [player]: { Uid, Model, Elapsed }
})

-- Client Exposed Methods
function FeedingService.Client:Start(player: Player, uid: string)
	return self.Server:Start(player, uid)
end

function FeedingService.Client:Stop(player: Player)
	self.Server:Stop(player)
	return { Status = true }
end

-- Public Methods
function FeedingService:Start(player: Player, uid: string)
	local saved = typeof(uid) == "string" and (self.DataService:GetValue(player, "Animals") or {})[uid]
	local model = self.AnimalService.Models[player] and self.AnimalService.Models[player][uid]
	if not saved or not saved.Active or not model then
		return { Status = false }
	end
	local problem = self:problem(player, saved)
	if problem then
		return { Status = false, NotificationData = problem }
	end
	self:Stop(player)
	local session = { Uid = uid, Model = model, Elapsed = 0 }
	self.Sessions[player] = session
	model:SetAttribute("FeedingBy", player.UserId)
	player:SetAttribute("FeedingUid", uid)
	if feedingConfig.LockTools then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:UnequipTools() -- hands free to feed; the hotbar stays visible
			session.ToolWatch = player.Character.ChildAdded:Connect(function(child)
				if child:IsA("Tool") then
					task.defer(function()
						if self.Sessions[player] == session and child.Parent == humanoid.Parent then
							humanoid:UnequipTools()
						end
					end)
				end
			end)
		end
	end
	return { Status = true }
end

-- Ends their feeding (quietly; message, if given, tells them why it ended by itself).
function FeedingService:Stop(player: Player, message: { [string]: any }?)
	local session = self.Sessions[player]
	if not session then
		return
	end
	self.Sessions[player] = nil
	if session.ToolWatch then
		session.ToolWatch:Disconnect()
	end
	if session.Model.Parent then
		session.Model:SetAttribute("FeedingBy", nil)
	end
	if player.Parent then
		player:SetAttribute("FeedingUid", nil)
		self.Client.Stopped:Fire(player, message)
	end
end

-- Private Methods
-- Why it can't eat (a notification), or nil if it can.
function FeedingService:problem(player: Player, saved)
	if self.TreeService:GetFruits(player) <= 0 then
		return notification(`{notificationConfig.Bad("Out")} Of {treesConfig.Currency.Name}!`, "Decline")
	end
	if feedingConfig.Fullness(saved) >= 1 then
		return notification(`Already {notificationConfig.Good("Fully Fed")}!`, "Decline")
	end
	if not self:onPlot(player) then
		return notification(`Stand On {notificationConfig.Highlight("Your Plot")}!`, "Decline")
	end
	return nil
end

function FeedingService:onPlot(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local plot = self.PlotService:GetPlayerPlot(player)
	local area = plot and PlotArea.Get(plot)
	return root ~= nil and area ~= nil and PlotArea.Contains(area, root.Position)
end

-- One bite: up to its Eat of their Fruits (no more than it has room for), and it grows.
function FeedingService:bite(player: Player, session)
	local saved = (self.DataService:GetValue(player, "Animals") or {})[session.Uid]
	if not saved or not saved.Active or not session.Model.Parent then
		self:Stop(player)
		return
	end
	local problem = self:problem(player, saved)
	if problem then
		self:Stop(player, problem)
		return
	end

	local base = saved.BaseWeight or saved.Weight or 1
	local maxFruits = feedingConfig.MaxFruits(saved.Animal, base, saved.Mutation)
	local fed = saved.Fed or 0
	local fruits = self.TreeService:GetFruits(player)
	-- On the tutorial's feed step, its FillWith Fruits fill any animal right up: each one counts for more.
	local fillWith, feedSeconds = self.TutorialService:FeedFill(player)
	local perFruit = if fillWith then maxFruits / fillWith else 1
	local room = math.ceil((maxFruits - fed) / perFruit - 1e-6) -- Fruits it still has room for
	local perBite = feedingConfig.EatPerBite(saved.Animal, saved.Mutation)
	if fillWith and feedSeconds then
		-- (whatever the animal, it takes feedSeconds to fill: a share of a Fruit left over carries to the next bite,
		-- so 2.5 a bite eats 2, 3, 2, 3...)
		session.FeedCarry = (session.FeedCarry or 0) + fillWith * feedingConfig.Interval / feedSeconds
		perBite = math.max(1, math.floor(session.FeedCarry + 1e-6))
		session.FeedCarry -= perBite
	end
	local eaten = math.min(perBite, fruits, room)
	if eaten <= 0 then
		self:Stop(player)
		return
	end
	local newFed = if eaten >= room then maxFruits else math.min(fed + eaten * perFruit, maxFruits)
	self.DataService:GetValueObject(player, "Fruits"):Set(fruits - eaten)
	knit.GetService("MetricsService"):Economy(player, "Fruits", -eaten, fruits - eaten, "Gameplay", "Feeding")
	knit.GetService("MetricsService"):AnimalFed(player) -- the end of their Watering funnel
	self.DataService:GetValueObject(player, "Animals"):Update(function(animals)
		animals[session.Uid].Fed = newFed
		animals[session.Uid].BaseWeight = base
	end)
	session.Model:SetAttribute("BaseWeight", base) -- first, so its new $/s counts from it
	self.AnimalService:SetWeight(player, session.Uid, feedingConfig.WeightAt(base, newFed, maxFruits))

	local model = session.Model
	model:SetAttribute("Fullness", newFed / maxFruits)
	model:SetAttribute("Bites", (model:GetAttribute("Bites") or 0) + 1)
	if newFed >= maxFruits then
		task.spawn(knit.GetService("BadgeService").Award, knit.GetService("BadgeService"), player, "FullyFed")
		self:Stop(player, notification(
			`{notificationConfig.Rarity(animalsConfig.DisplayName(saved.Animal, saved.Mutation), rarityOf(saved))} {notificationConfig.Good("Fully Fed")}!`,
			feedingConfig.FullSound
		))
	end
end

-- LifeCycle
function FeedingService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.AnimalService = knit.GetService("AnimalService")
	self.PlotService = knit.GetService("PlotService")
	self.TreeService = knit.GetService("TreeService")
	self.TutorialService = knit.GetService("TutorialService")

	Players.PlayerRemoving:Connect(function(player: Player)
		self:Stop(player)
	end)
end

function FeedingService:KnitStart()
	RunService.Heartbeat:Connect(function(deltaTime: number)
		for player, session in self.Sessions do
			if not session.Model.Parent then
				self:Stop(player)
			elseif not self:onPlot(player) then
				self:Stop(player, notification(`Feeding {notificationConfig.Bad("Stopped")}!`, "Generic"))
			else
				session.Elapsed += deltaTime
				if session.Elapsed >= feedingConfig.Interval then
					session.Elapsed -= feedingConfig.Interval
					self:bite(player, session)
				end
			end
		end
	end)
end

return FeedingService
