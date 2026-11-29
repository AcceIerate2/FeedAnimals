-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Packages
local Signal = require(ReplicatedStorage.src.Packages.Signal)
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local plotConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.plotConfig)
local plotUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.plotUpgradeConfig)

-- Modules
local Fences = require(script.fences)

-- Helper Functions
local failed = notificationConfig.Failed

-->
local PlotService = knit.CreateService({
	Name = "PlotService",
	Client = {
		Notify = knit.CreateSignal(), -- (notificationData): their plot grew from a Robux purchase
	},
	PlayerPlots = {},
	PlotOwners = {},
	UpgradeConfig = plotUpgradeConfig,
	PlotLoaded = Signal.new(), -- (player, plot): their eggs and animals can go out on it
	PlotUnloaded = Signal.new(), -- (player, plot): about to be handed back, clear it
})

-- Client Exposed Methods
function PlotService.Client:GetPlot(player: Player): Model?
	return self.Server:GetPlayerPlot(player)
end

function PlotService.Client:UpgradePlot(player: Player)
	return self.Server:UpgradePlot(player)
end

-- Public Methods
function PlotService:GetPlayerPlot(player: Player): Model?
	return self.PlayerPlots[player]
end

function PlotService:GetPlotLevel(player: Player): number
	local level = self.DataService:GetValue(player, "PlotLevel")
	return math.clamp(if typeof(level) == "number" then level else 1, 1, self.UpgradeConfig.MaxLevel)
end

-- The most animals the player can keep on their plot; the only thing plot upgrades raise.
function PlotService:GetMaxAnimals(player: Player): number
	return self.UpgradeConfig.GetLevel(self:GetPlotLevel(player)).MaxAnimals
end

function PlotService:UpgradePlot(player: Player)
	local plot = self:GetPlayerPlot(player)
	if not plot then
		return { Status = false }
	end

	local nextLevel = self:GetPlotLevel(player) + 1
	if nextLevel > self.UpgradeConfig.MaxLevel then
		return failed(`Plot {notificationConfig.Highlight("Maxed")}!`)
	end

	local cost = self.UpgradeConfig.Levels[nextLevel].Cost
	if not self.CashService:CanAfford(player, cost) then
		return failed(`Need {notificationConfig.Cash(cost, "Bad")}!`)
	end

	self.CashService:ManipulatePlayerCash(player, -cost, "Addition", nil, nil, { Type = "Shop", Sku = "Plot Upgrade", Detail = `Level - {nextLevel}` })
	self:setLevel(player, plot, nextLevel)
	knit.GetService("MetricsService"):Upgraded(player, "Plot", nextLevel, "Cash")
	return { Status = true, NotificationData = self:upgraded(nextLevel) }
end

-- What they're told when their plot reaches this level, bought with cash or Robux.
function PlotService:upgraded(level: number)
	return notificationConfig.Make(
		`Plot {notificationConfig.Good("Upgraded")}! Max {notificationConfig.Good(self.UpgradeConfig.Levels[level].MaxAnimals)}`,
		"Generic",
		{ Layer = SoundService.src.Sfx.Upgrade.Plot }
	)
end

function PlotService:LoadPlot(player: Player): Model?
	local existingPlot = self:GetPlayerPlot(player)
	if existingPlot then
		return existingPlot
	end
	if player.Parent ~= Players then
		return nil
	end

	for _, plot in ipairs(self.Plots:GetChildren()) do
		local spawnPart = plot:FindFirstChild("Spawn")
		if not plot:IsA("Model") or not spawnPart or not spawnPart:IsA("BasePart") or self.PlotOwners[plot] then
			continue
		end

		self.PlayerPlots[player] = plot
		self.PlotOwners[plot] = player
		plot:AddPersistentPlayer(player)
		plot:SetAttribute("OwnerUserId", player.UserId)
		self:updateOverhead(plot, player)
		self:applyLevel(plot, self:GetPlotLevel(player))
		self.PlotLoaded:Fire(player, plot)
		return plot
	end

	return nil
end

function PlotService:DisconnectPlot(player: Player)
	local plot = self:GetPlayerPlot(player)
	if not plot then
		return
	end

	self.PlotUnloaded:Fire(player, plot)
	self.PlayerPlots[player] = nil
	self.PlotOwners[plot] = nil
	plot:SetAttribute("OwnerUserId", nil)
	self:updateOverhead(plot, nil)
	self:applyLevel(plot, 1)

	-- Roblox drops persistence itself once the player leaves, and this errors if they're already gone.
	if player.Parent == Players then
		plot:RemovePersistentPlayer(player)
	end
end

function PlotService:SpawnCharacter(player: Player, character: Model)
	local plot = self:GetPlayerPlot(player)
	if not plot then
		return
	end

	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not root or not root:IsA("BasePart") or not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	if player.Parent ~= Players or player.Character ~= character or self:GetPlayerPlot(player) ~= plot or humanoid.Health <= 0 then
		return
	end

	local spawnPart = plot:FindFirstChild("Spawn")
	if not spawnPart or not spawnPart:IsA("BasePart") then
		return
	end

	local height = spawnPart.Size.Y / 2 + character:GetExtentsSize().Y / 2 + 0.5
	local target = spawnPart.CFrame * CFrame.new(0, height, 0)
	-- Their screen loads the plot's surroundings first (the ground under the plots isn't part of the plot, and
	-- streaming has only loaded the area round the holding spawn), or they'd drop through the unloaded ground.
	pcall(player.RequestStreamAroundAsync, player, target.Position, 8)
	if player.Parent ~= Players or player.Character ~= character or humanoid.Health <= 0 then
		return
	end
	character:PivotTo(target)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

-- Private Methods
function PlotService:setLevel(player: Player, plot: Model, level: number)
	self.DataService:GetValueObject(player, "PlotLevel"):Set(level)
	self:applyLevel(plot, level)
end

-- The plot's attributes are what clients read for the sign (and what animal systems can check).
function PlotService:applyLevel(plot: Model, level: number)
	local data = self.UpgradeConfig.GetLevel(level)
	plot:SetAttribute("PlotLevel", level)
	plot:SetAttribute("MaxAnimals", data.MaxAnimals)
	if data.Fence then
		Fences.Apply(plot, data.Fence) -- its fence's look for that level (fenceStylesConfig)
	end
end

-- Players walk through the cash button and signs (plotConfig.NonCollidable); touch parts still work.
function PlotService:makeNonCollidable(plot: Model)
	for _, name in plotConfig.NonCollidable do
		local model = plot:FindFirstChild(name)
		for _, part in if model then model:GetDescendants() else {} do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
	end
end

function PlotService:updateOverhead(plot: Model, player: Player?)
	local overhead = plot:FindFirstChild("OverheadUI")
	local ui = overhead and overhead:FindFirstChild("UI")
	if not ui or not ui:IsA("BillboardGui") then
		return
	end

	local nameLabel = ui:FindFirstChild("Name")
	local avatar = ui:FindFirstChild("Avatar")
	if nameLabel and nameLabel:IsA("TextLabel") then
		nameLabel.Text = if player then player.DisplayName else "N/A"
	end
	if avatar and avatar:IsA("ImageLabel") then
		avatar.Image = if player then `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=420&h=420` else ""
	end
	ui.Enabled = player ~= nil
end

-- LifeCycle
function PlotService:KnitInit()
	self.PlayerService = knit.GetService("PlayerService")
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.Plots = workspace:WaitForChild("Plots")

	for _, plot in ipairs(self.Plots:GetChildren()) do
		if plot:IsA("Model") then
			plot.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
			plot:SetAttribute("OwnerUserId", nil)
			self:updateOverhead(plot, nil)
			self:applyLevel(plot, 1)
			self:makeNonCollidable(plot)
		end
	end

	self.PlayerService.CharacterAdded:Connect(function(player: Player, character: Model)
		self:SpawnCharacter(player, character)
	end)
	-- A character that was already waiting at the holding spawn before their plot loaded goes there now.
	self.PlotLoaded:Connect(function(player: Player)
		local character = player.Character
		if character then
			task.spawn(self.SpawnCharacter, self, player, character)
		end
	end)
end

return PlotService
