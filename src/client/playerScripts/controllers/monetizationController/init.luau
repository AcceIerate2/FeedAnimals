-- Roblox Services
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Packages
local Signal = require(ReplicatedStorage.src.Packages.Signal)
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local pricesConfig = require(ReplicatedStorage.src.GameConfiguration.General.robuxPricesConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)

-- Sfx
local MonetizationSounds =
	SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("MonetizationSounds") :: Folder
local promptSfx = MonetizationSounds:WaitForChild("Prompt") :: Sound

-- Helper Functions
local function commas(value: number): string
	return (tostring(math.floor(value)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-->
local MonetizationController = knit.CreateController({
	Name = "MonetizationController",
	Items = {} :: { [string]: { [string]: any } }, -- ["Product:<id>" / "GamePass:<id>"]: its live price
	PriceChanged = Signal.new(), -- a price loaded, or changed on Roblox

	PurchaseProcessingChanged = Signal.new(),
	PromptOpened = Signal.new(), -- (purchaseType "Product" | "GamePass", id) when a Roblox purchase prompt opens
	PromptClosed = Signal.new(), -- (purchased: boolean) when it closes
	PromptActive = false,
})

-- What this player pays, as button text ("1,499"). notSetUp: the price planned for one with no product yet.
function MonetizationController:PriceText(itemType: "Product" | "GamePass", id: number?, notSetUp: number?): string
	if not id or id == 0 then
		return if notSetUp then commas(notSetUp) else pricesConfig.NotSetUp
	end
	local item = self:priceItem(itemType, id)
	if not item.Loaded then
		return pricesConfig.Loading
	end
	return if item.Price then commas(item.Price) else pricesConfig.OffSale
end

-- The price on Roblox before this player's discounts, to compare offers by (nil until loaded).
function MonetizationController:GetBasePrice(itemType: "Product" | "GamePass", id: number?): number?
	if not id or id == 0 then
		return nil
	end
	return self:priceItem(itemType, id).Base
end

-- Private Methods
function MonetizationController:priceItem(itemType: "Product" | "GamePass", id: number)
	local key = `{itemType}:{id}`
	local item = self.Items[key]
	if not item then
		item = { Type = itemType, Id = id, Loaded = false, CheckAt = 0 }
		self.Items[key] = item
		self:loadPrice(item)
	end
	return item
end

-- Asked from the client: the server can't know this player's discounts.
function MonetizationController:loadPrice(item)
	item.CheckAt = math.huge -- while it's asking
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, item.Id, Enum.InfoType[item.Type])
		if not ok or typeof(info) ~= "table" then
			item.CheckAt = os.clock() + pricesConfig.Retry -- keeps the last price it had
			return
		end
		local onSale = info.IsForSale ~= false and typeof(info.PriceInRobux) == "number"
		local price = if onSale then info.PriceInRobux else nil
		local base = if onSale then info.UserBasePriceInRobux or price else nil
		local changed = not item.Loaded or item.Price ~= price or item.Base ~= base
		item.Loaded, item.Price, item.Base = true, price, base
		item.CheckAt = os.clock() + pricesConfig.Refresh
		if changed then
			self.PriceChanged:Fire()
		end
	end)
end

function MonetizationController:refreshPrices()
	local now = os.clock()
	for _, item in self.Items do
		if now >= item.CheckAt then
			self:loadPrice(item)
		end
	end
end

-- Public Methods
function MonetizationController:purchased()
	self.NotificationController:Push(notificationConfig.Make(`Thanks For Your {notificationConfig.Good("Purchase")}!`, "Accept"))
end

-- source: where it was opened from, for the Robux Prompt funnel (analyticsConfig.PromptSources).
function MonetizationController:promptPurchase(purchaseType: string, id: number, source: string?)
	if not TypeCheck.string(purchaseType) then
		warn("[purchaseType] arg must be a string")
		return
	end

	if not TypeCheck.number(id) then
		warn("[id] arg must be a number")
		return
	end

	if self.PromptActive then
		return
	end
	self.PromptActive = true

	promptSfx:Play()
	self.PurchaseProcessingChanged:Fire(self.PromptActive)

	if purchaseType:lower() == "gamepass" then
		purchaseType = "GamePass"
	end

	self.PromptOpened:Fire(purchaseType, id, source or "Other")
	MarketplaceService[`Prompt{purchaseType}Purchase`](MarketplaceService, Players.LocalPlayer, id)
	-- Both "finished" events pass whether it was bought third.
	MarketplaceService[`Prompt{purchaseType}PurchaseFinished`]:Once(function(_, _, purchased)
		self.PromptActive = false
		self.PurchaseProcessingChanged:Fire(self.PromptActive)
		self.PromptClosed:Fire(purchased == true)
	end)
end

function MonetizationController:KnitInit()
	self.Service = knit.GetService("MonetizationService")
	-- Products each say what they gave, so only passes get the thanks (or it'd be two messages for one purchase).
	self.Service.UserPurchased:Connect(function(itemType: string?)
		if itemType == "GamePass" then
			self:purchased()
		end
	end)

	self.NotificationController = knit.GetController("NotificationController")
end

function MonetizationController:KnitStart()
	task.spawn(function()
		while true do
			task.wait(pricesConfig.Retry)
			self:refreshPrices()
		end
	end)
end

return MonetizationController
