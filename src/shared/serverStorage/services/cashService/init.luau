-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-->
local CashService = knit.CreateService({
	Name = "CashService",
	Client = {
		CashChanged = knit.CreateSignal(),
	},
})

-- Client Exposed Methods
function CashService.Client:getCash(player: Player)
	local amount = self.Server:getCashValueObject(player):Get()
	return {
		Status = true,
		Amount = amount or 0,
	}
end

-- Private Methods
function CashService:getCashValueObject(player: Player)
	assert(TypeCheck.Instance(player), "player arg must be a player")
	return self.DataService:GetValueObject(player, "Cash")
end

-- Public Methods
-- passive: income that just ticks in (animals), so the HUD counts it up quietly instead of flying cash in.
-- reason: what it was for, for the Economy dashboard ({ Type = "Shop", Sku = "Tree Upgrade", Detail = "Level - 4" });
-- without one it isn't logged.
export type Reason = { Type: string, Sku: string, Detail: string? }

function CashService:ManipulatePlayerCash(
	player: Player,
	change: number,
	arithmeticType: string,
	clientDelay: number?,
	passive: boolean?,
	reason: Reason?
)
	assert(TypeCheck.Instance(player), "player arg must be a player")
	assert(TypeCheck.number(change), "change arg must be a number")
	assert(TypeCheck.string(arithmeticType), "arithmeticType must be a string")

	if change == 0 then
		return
	end

	local cashValueObject = self:getCashValueObject(player)
	local before = cashValueObject:Get() or 0
	if arithmeticType == "Addition" then
		cashValueObject:Set(cashValueObject:Get() + change)
	elseif arithmeticType == "Multiplication" then
		cashValueObject:Set(cashValueObject:Get() * change)
	elseif arithmeticType == "Division" then
		cashValueObject:Set(cashValueObject:Get() / change)
	else
		error(`Invalid arithmeticType: {arithmeticType}`)
	end

	local after = cashValueObject:Get() or 0
	self.Client.CashChanged:Fire(player, after, clientDelay or 0, passive == true)
	if reason then
		knit.GetService("MetricsService"):Economy(player, "Cash", after - before, after, reason.Type, reason.Sku, reason.Detail)
	end
end

function CashService:CanAfford(player: Player, numberToBeComparedTo: number)
	assert(TypeCheck.Instance(player), "player arg must be a player")
	assert(TypeCheck.number(numberToBeComparedTo), "numberToBeComparedTo arg must be a number")
	return self:getCashValueObject(player):Get() >= numberToBeComparedTo
end

-- LifeCycle
function CashService:KnitInit()
	self.DataService = knit.GetService("DataService")
end

return CashService
