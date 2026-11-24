local RobuxPricesConfig = {}

--[[
	Every Robux button shows the price set on Roblox (Creator Dashboard / Open Cloud), looked up on each player's
	own client, as it's theirs (Roblox Plus members pay less): MonetizationController.
]]
RobuxPricesConfig.Refresh = 300 -- seconds between checks for changed prices
RobuxPricesConfig.Retry = 10 -- seconds before asking again for one that didn't load
RobuxPricesConfig.Loading = "..." -- until it's loaded
RobuxPricesConfig.OffSale = "N/A" -- taken off sale on Roblox
RobuxPricesConfig.NotSetUp = "SOON" -- no product and no price planned
-- A receipt can arrive as they join: seconds it waits for their save and plot before being left for next time.
RobuxPricesConfig.ReceiptWait = 30

return RobuxPricesConfig
