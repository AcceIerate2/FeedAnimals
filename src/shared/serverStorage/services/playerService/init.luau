-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)
local Signal = require(ReplicatedStorage.src.Packages.Signal)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local InstanceCreator = require(ReplicatedStorage.src.utility.InstanceCreator)
local CollisionHandler = require(ReplicatedStorage.src.utility.CollisionHandler)

-->
local PlayerService = knit.CreateService({
	Name = "PlayerService",
	Client = {},
	DisconnectFunctions = {},
	CharacterAdded = Signal.new(),
})

-- Private Methods
function PlayerService:load(player: Player)
	if self.DisconnectFunctions[player] or player.Parent ~= Players then
		return
	end

	self.DisconnectFunctions[player] = {}
	local playerDisconnectFunctions = self.DisconnectFunctions[player]

	-- ProfileStoreService
	local profile, profileStoreDisconnectFunction = self.ProfileStoreService:newSession(player)
	playerDisconnectFunctions.profileStoreDisconnectFunction = profileStoreDisconnectFunction
	if not profile or player.Parent ~= Players or self.DisconnectFunctions[player] ~= playerDisconnectFunctions then
		self.ProfileStoreService:endSession(player)
		self:unload(player)
		return
	end

	-- DataService (a failure here would leave their screen waiting forever for Synced: kick with the reason instead)
	local connected, connectError = pcall(self.DataService.ConnectProfile, self.DataService, player, profile.Data)
	if not connected then
		warn(`[PlayerService] Couldn't load {player.Name}'s data: {connectError}`)
		self:unload(player)
		player:Kick("Your data failed to load - please rejoin")
		return
	end
	playerDisconnectFunctions.dataServiceDisconnectFunction = {
		Function = self.DataService.DisconnectProfile,
		Args = { self.DataService, player },
	}

	-- PlotService
	local plot = self.PlotService:LoadPlot(player)
	if not plot then
		self:unload(player)
		player:Kick("No plots available - Please join another server")
		return
	end
	playerDisconnectFunctions.plotDisconnectFunction = {
		Function = self.PlotService.DisconnectPlot,
		Args = { self.PlotService, player },
	}

	-- Gamepasses
	local passesLoaded, passError = pcall(self.MonetizationService.loadGamepasses, self.MonetizationService, player)
	if not passesLoaded then
		warn(`[PlayerService] Gamepasses for {player.Name}: {passError}`) -- (not worth stopping their load over)
	end

	-- BadgeService (in the background: a slow badge request mustn't hold up their loading)
	task.spawn(self.BadgeService.awardWelcomeBadges, self.BadgeService, player)
	if player.Parent ~= Players or self.DisconnectFunctions[player] ~= playerDisconnectFunctions then
		return
	end

	-- CharacterAdded Connection
	local function characterAdded(Character: Model)
		CollisionHandler.ToggleCollisionProperties(Character, {
			CollisionGroup = "PlayerCollisions",
		}, {})

		self.CharacterAdded:Fire(player, Character)
	end

	local characterConnection = player.CharacterAdded:Connect(characterAdded)
	playerDisconnectFunctions.characterDisconnectFunction = {
		Function = function()
			characterConnection:Disconnect()
		end,
		Args = {},
	}
	if player.Character then
		characterAdded(player.Character)
	end

	-- Signal Player is ready
	InstanceCreator("BoolValue", "Synced", player)
end

function PlayerService:unload(player: Player)
	local playerDisconnectFunctions = self.DisconnectFunctions[player]
	if not TypeCheck.table(playerDisconnectFunctions) then
		return
	end
	self.DisconnectFunctions[player] = nil

	for disconnectFunctionName: string, data in pairs(playerDisconnectFunctions) do
		local functionToCall = data["Function"]
		assert(typeof(functionToCall) == "function", `{disconnectFunctionName} does not have a function to call`)

		local args = data["Args"]
		assert(TypeCheck.table(args), "Args must be a table")

		local success, err = pcall(functionToCall, table.unpack(args))
		if not success then
			warn(`Failed to clean up {disconnectFunctionName} for {player.Name}: {err}`)
		end
	end
end

-- LifeCycle
function PlayerService:KnitInit()
	self.ProfileStoreService = knit.GetService("ProfileStoreService")
	self.DataService = knit.GetService("DataService")
	self.MonetizationService = knit.GetService("MonetizationService")
	self.BadgeService = knit.GetService("BadgeService")
	self.PlotService = knit.GetService("PlotService")
end

function PlayerService:KnitStart()
	-- Player Connections
	Players.PlayerAdded:Connect(function(player: Player)
		self:load(player)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		self:unload(player)
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			self:load(player)
		end)
	end

	-- if the server shuts down
	game:BindToClose(function()
		local playersInServer = Players:GetPlayers()
		for _, player in pairs(playersInServer) do
			self:unload(player)
		end
	end)
end

return PlayerService
