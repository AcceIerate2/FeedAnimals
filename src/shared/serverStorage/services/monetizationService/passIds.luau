-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)

--[[
	EVERY game pass the game sells, and what each gives. The list is at the bottom: one line a pass.
	(Developer products: productIds, beside this.)

	The id numbers are in shopConfig.Passes (the buttons need them on the client), looked up here by name.

	A new pass:
		1. Create it on Roblox and put its PassId in shopConfig.Passes.
		2. Add its line to the list.
	The server warns as it starts about any PassId in GameConfiguration with no line here.

	Grant(player, init): init is true when it's only loading a pass they already own as they join.
]]
local PassIds = {}

-- Helper Functions
local function add(name: string, id: number?, grant: (Player, boolean) -> ())
	if not id or id == 0 then
		return -- no pass made for it yet
	end
	if PassIds[id] then
		warn(`[passIds] {name} has the same id ({id}) as {PassIds[id].Name}: each needs its own`)
		return
	end
	PassIds[id] = { Name = name, Grant = grant }
end

-- What each gives ---------------------------------------------------------------------------------------------

-- A shop pass sets the player attribute named after it, which whatever it boosts reads (shopConfig.PassMultiplier).
local function shopPass(id: string)
	local offer = shopConfig.Offers[id]
	if not offer then
		warn(`[passIds] There's no pass {id} in shopConfig`)
		return
	end
	add(id, offer.PassId, function(player: Player, init: boolean)
		player:SetAttribute(id, true)
		if not init then
			knit.GetService("ShopService").Client.Purchased:Fire(player, id, { { Type = "Pass", Pass = id } })
		end
	end)
end

-- THE LIST ----------------------------------------------------------------------------------------------------

shopPass("DoubleGrowth") -- x2 Growth: eggs grow twice as fast
shopPass("DoubleMoney") -- x2 Money: animals earn twice as much
shopPass("FastPick") -- Fast Pick: boss eggs picked up in 0.5s

return PassIds
