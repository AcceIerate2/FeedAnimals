-- Roblox Services
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local SafeFunctionCaller = require(ReplicatedStorage.src.utility.SafeFunctionCaller)

-- Config
local pricesConfig = require(ReplicatedStorage.src.GameConfiguration.General.robuxPricesConfig)

-->
local MonetizationService = knit.CreateService({
	Name = "MonetizationService",
	Client = {
		UserPurchased = knit.CreateSignal(),
	},

	ProductIds = require(script.productIds), -- every developer product and what it gives
	PassIds = require(script.passIds), -- every game pass and what it gives
	Processing = {}, -- [PurchaseId]: true while that receipt is being granted
})

function MonetizationService.Client:getMonetizationItemInfo(
	_player: Player,
	monetizationType: "Product" | "GamePass",
	id: number
)
	return self.Server:getMonetizationItemInfo(monetizationType, id)
end

function MonetizationService:getMonetizationItemInfo(
	monetizationType: "Product" | "GamePass",
	id: number
): { [string]: any }
	assert(TypeCheck.string(monetizationType), "monetizationType arg must be a string")
	assert(TypeCheck.number(id), "id arg must be a number")

	if monetizationType:lower() == "gamepass" then
		monetizationType = "GamePass"
	end

	local status: boolean, response: { [string]: any } = SafeFunctionCaller(
		MarketplaceService.GetProductInfoAsync,
		MarketplaceService,
		id,
		Enum.InfoType[monetizationType]
	)

	return status and response or {}
end

function MonetizationService:gamepassPurchaseHandler(player: Player, passId: number, init: boolean)
	assert(TypeCheck.Instance(player), "player arg must be a Player")
	assert(TypeCheck.number(passId), "passId arg must be a number")

	local pass = self.PassIds[passId]
	if not pass then
		return
	end

	if init == nil then
		init = false
	end

	pass.Grant(player, init)
end

function MonetizationService:loadGamepasses(player: Player)
	local userId = player.UserId

	for passId: number in pairs(self.PassIds) do
		local status, owns =
			SafeFunctionCaller(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, userId, passId)

		if not status or not owns then
			continue
		end

		self:gamepassPurchaseHandler(player, passId, true)
	end
end

function MonetizationService:productPurchaseHandler(player: Player, productId: number) -- Exposed Method for other services to call
	local product = self.ProductIds[productId]
	if not product then
		return
	end
	-- Once: a retry would pay out again whatever it gave before failing.
	local ok, err = pcall(product.Grant, player)
	if not ok then
		warn(`[MonetizationService] {product.Name} wasn't granted: {err}`)
	end
end

-- Roblox can deliver a receipt again while its handler is still waiting: only one at a time grants it.
function MonetizationService:processReceipt(receiptInfo)
	local purchaseId = receiptInfo.PurchaseId
	if self.Processing[purchaseId] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	self.Processing[purchaseId] = true
	local ok, decision = pcall(self.grantReceipt, self, receiptInfo)
	self.Processing[purchaseId] = nil
	if not ok then
		warn(`[MonetizationService] Receipt {purchaseId} failed: {decision}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return decision
end

-- Their save and plot in (a receipt resent as they join beats both). Returns whether it can be granted.
function MonetizationService:waitUntilReady(player: Player): boolean
	local deadline = os.clock() + pricesConfig.ReceiptWait
	while player.Parent == Players and os.clock() < deadline do
		if self.DataService:GetProfile(player) and self.PlotService:GetPlayerPlot(player) then
			return true
		end
		task.wait(0.25)
	end
	return player.Parent == Players and self.DataService:GetProfile(player) ~= nil
end

function MonetizationService:grantReceipt(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player or not self:waitUntilReady(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseHistoryValueObject = self.DataService:GetValueObject(player, "PurchaseHistory")
	local history = purchaseHistoryValueObject:Get() or {}

	local purchaseKey = receiptInfo.PurchaseId
	if history[purchaseKey] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local product = self.ProductIds[receiptInfo.ProductId]
	if not product then
		warn(`[MonetizationService] Product {receiptInfo.ProductId} isn't in productIds`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local gift = self.GiftService:peekGiftRequest(player)
	if gift then
		self.GiftService:clearGiftRequest(player)
		if product.Giftable then
			player = gift.OtherPlayer
		end
	end

	-- Once, never retried here: a retry would pay out again whatever it gave before failing. Roblox resends it.
	local handlerSucceeded, handlerResult = pcall(product.Grant, player)
	if not handlerSucceeded then
		warn(`[MonetizationService] {product.Name} ({receiptInfo.ProductId}) wasn't granted: {handlerResult}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- By its PurchaseId, so a receipt delivered again grants nothing. (Not Insert: its first argument is a path.)
	local saved, saveError = pcall(purchaseHistoryValueObject.Update, purchaseHistoryValueObject, function(saving)
		saving[purchaseKey] = handlerResult or true
	end, { Key = purchaseKey })
	if not saved then
		warn(`[MonetizationService] Granted {purchaseKey} but couldn't record it: {saveError}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	self.Client.UserPurchased:Fire(player, "Product")
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Warns about anything GameConfiguration puts an id on that isn't listed in productIds / passIds (players could pay
-- and get nothing), and any id that's on two different items. Returns the warnings.
function MonetizationService:audit(): { string }
	local warnings, usedBy, seen = {}, {}, {}
	local function scan(value, where: string)
		if seen[value] then
			return
		end
		seen[value] = true
		for key, child in value do
			if typeof(child) == "table" then
				scan(child, `{where}.{tostring(key)}`)
			elseif typeof(key) == "string" and typeof(child) == "number" and child ~= 0 then
				local isPass = key:match("PassId$") ~= nil
				if not isPass and not key:match("ProductId$") then
					continue
				end
				local at = `{where}.{key}`
				local listed = if isPass then self.PassIds[child] else self.ProductIds[child]
				if not listed then
					table.insert(warnings, `{at} ({child}) has no line in {if isPass then "passIds" else "productIds"}`)
				end
				local use = `{if isPass then "pass" else "product"} {child}`
				if usedBy[use] then
					table.insert(warnings, `{at} has the same id ({child}) as {usedBy[use]}`)
				end
				usedBy[use] = at
			end
		end
	end
	for _, module in ReplicatedStorage.src.GameConfiguration:GetDescendants() do
		if module:IsA("ModuleScript") then
			local ok, config = pcall(require, module)
			if ok and typeof(config) == "table" then
				scan(config, module.Name)
			end
		end
	end
	return warnings
end

function MonetizationService:KnitStart()
	task.spawn(function()
		for _, warning in self:audit() do
			warn(`[MonetizationService] {warning}`)
		end
	end)
end

function MonetizationService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.GiftService = knit.GetService("GiftService")
	self.PlotService = knit.GetService("PlotService")

	MarketplaceService.ProcessReceipt = function(receiptInfo)
		return self:processReceipt(receiptInfo)
	end

	MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(userId: number, productId: number, purchased: boolean)
			if purchased then
				return
			end

			local player = Players:GetPlayerByUserId(userId)
			if not player then
				return
			end

			self.GiftService:clearGiftRequest(player)
		end
	)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, purchased: boolean)
			local gift = self.GiftService:peekGiftRequest(player)
			if gift then
				self.GiftService:clearGiftRequest(player)
				if purchased then
					local other = gift.OtherPlayer
					if other then
						player = other
					end
				end
			end

			if not purchased then
				return
			end

			self.Client.UserPurchased:Fire(player, "GamePass")
			self:gamepassPurchaseHandler(player, passId, false)
		end
	)
end

return MonetizationService
