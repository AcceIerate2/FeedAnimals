-- Config
local zonesConfig = require(script.Parent.Parent.GameConfiguration.Gameplay.zonesConfig)

-->
-- Where players can fight: over the Ground of zonesConfig.Pvp.FromZone or any zone listed after it. Used by
-- the server to allow hits (and the client, so it only swings at players it could hurt).
local PvpArea = {}

-- The zone names that are PvP, from FromZone on.
local pvpZones = {}
local reached = false
for _, zone in zonesConfig.Zones do
	reached = reached or zone.Zone == zonesConfig.Pvp.FromZone
	if reached then
		table.insert(pvpZones, zone.Zone)
	end
end

function PvpArea.Contains(position: Vector3): boolean
	local zones = workspace:FindFirstChild("Zones")
	if not zones then
		return false
	end
	for _, name in pvpZones do
		local zone = zones:FindFirstChild(name)
		local ground = zone and zone:FindFirstChild("Ground")
		if ground and ground:IsA("BasePart") then
			-- Over its footprint, at any height.
			local offset = ground.CFrame:PointToObjectSpace(position)
			if math.abs(offset.X) <= ground.Size.X / 2 and math.abs(offset.Z) <= ground.Size.Z / 2 then
				return true
			end
		end
	end
	return false
end

return PvpArea
