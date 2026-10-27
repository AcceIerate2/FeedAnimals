-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)

-->
local ShopService = knit.CreateService({
	Name = "ShopService",
	Client = {},
	Config = shopConfig,
})

-- Private Methods
-- Grant types that have a game system behind them. Health, eggs and pets get added here once those exist.
function ShopService:getGranters()
	return {
		Cash = function(player: Player, grant)
			self.CashService:ManipulatePlayerCash(player, grant.Amount, "Addition")
		end,
		Weapon = function(player: Player, grant)
			knit.GetService("WeaponService"):GiveWeapon(player, grant.Weapon)
		end,
	}
end

function ShopService:canGrant(grant): boolean
	local granters = self.Granters
	if grant.Type == "Bundle" then
		for _, item in grant.Items do
			if not granters[item.Type] then
				return false
			end
		end
		return true
	end
	return granters[grant.Type] ~= nil
end

function ShopService:grant(player: Player, grant)
	if grant.Type == "Bundle" then
		for _, item in grant.Items do
			self.Granters[item.Type](player, item)
		end
	else
		self.Granters[grant.Type](player, grant)
	end
	return true
end

function ShopService:registerProducts()
	for id, offer in self.Config.Offers do
		if not offer.ProductId or offer.ProductId == 0 then
			continue
		end
		if not self:canGrant(offer.Grant) then
			-- Registering it would take the Robux and give nothing, so leave the purchase unhandled.
			warn(`[ShopService] {id} has a ProductId but its rewards can't be granted yet`)
			continue
		end
		self.MonetizationService.ProductIds[offer.ProductId] = function(player: Player)
			return self:grant(player, offer.Grant)
		end
	end
end

-- Passes are flagged on the player; the system they unlock reads the attribute.
function ShopService:registerPasses()
	for id, offer in self.Config.Offers do
		if offer.PassId and offer.PassId ~= 0 then
			self.MonetizationService.PassIds[offer.PassId] = function(player: Player)
				player:SetAttribute(id, true)
			end
		end
	end
end

-- LifeCycle
function ShopService:KnitInit()
	self.MonetizationService = knit.GetService("MonetizationService")
	self.CashService = knit.GetService("CashService")
	self.Granters = self:getGranters()
	self:registerProducts()
	self:registerPasses()
end

return ShopService
