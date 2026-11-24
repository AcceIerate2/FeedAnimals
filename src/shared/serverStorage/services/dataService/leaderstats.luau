-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Utility Modules
local InstanceCreator = require(ReplicatedStorage.src.utility.InstanceCreator)

-->
local Leaderstats = {
	PlayerConnections = {},
	Config = require(ReplicatedStorage.src.GameConfiguration.Gameplay.leaderstatsConfig),
}

function Leaderstats:Setup(player: Player, playerData)
	local leaderstatsFolder = InstanceCreator("Folder", "leaderstats", player)

	self.PlayerConnections[player] = {}
	local playerConnectionsFolder = self.PlayerConnections[player]

	for _, entry in ipairs(self.Config.ValuesToDisplay) do
		-- { Name, Attribute }: a player attribute the server keeps up to date.
		if typeof(entry) == "table" then
			local stat = InstanceCreator("NumberValue", entry.Name, leaderstatsFolder) :: NumberValue
			local function refresh()
				local value = player:GetAttribute(entry.Attribute)
				stat.Value = if typeof(value) == "number" then value else 0
			end
			playerConnectionsFolder[entry.Name] = player:GetAttributeChangedSignal(entry.Attribute):Connect(refresh)
			refresh()
			continue
		end
		local valueName: string = entry
		local leaderstatsValueInstance: NumberValue =
			InstanceCreator("NumberValue", valueName, leaderstatsFolder) :: NumberValue

		local objectValue = playerData[valueName]
		leaderstatsValueInstance.Value = objectValue:Get()

		playerConnectionsFolder[valueName] = objectValue.Changed:Connect(function(newValue)
			leaderstatsValueInstance.Value = newValue
		end) :: RBXScriptConnection
	end
end

function Leaderstats:Clear(player: Player)
	local connections = self.PlayerConnections[player] or {}
	for _, connection: RBXScriptConnection in pairs(connections) do
		connection:Disconnect()
	end
	self.PlayerConnections[player] = nil
end

return Leaderstats
