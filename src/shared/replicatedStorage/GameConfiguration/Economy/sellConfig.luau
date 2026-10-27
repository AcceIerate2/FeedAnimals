-- Config
local beesConfig = require(script.Parent.Parent.Gameplay.beesConfig)

local SellConfig = {}

--[[
	The Sell stand: players sell what's in their hotbar, bees that aren't out on their plot and eggs that
	aren't planted. A bee sells for its SellValue (beesConfig) times its weight, an egg for EggShare of that
	(its bee's at the egg's weight).
]]
SellConfig.EggShare = 0.5
-- The Sell panel's "Total Value": it counts up or down to the new total as you pick cards.
SellConfig.TotalDisplay = {
	CountTime = 0.12, -- seconds it takes to count to the new total
}

SellConfig.StandDistance = 40 -- studs from the stand's Hitbox a player can sell from (stops selling from anywhere)

-- Public Methods
function SellConfig.BeeValue(beeId: string, weight: number?): number
	local bee = beesConfig.Bees[beeId]
	return if bee then math.floor(bee.SellValue * beesConfig.ValueMultiplier(weight)) else 0
end

function SellConfig.EggValue(eggId: string, weight: number?): number
	return math.floor(SellConfig.BeeValue(eggId, weight) * SellConfig.EggShare)
end

return SellConfig
