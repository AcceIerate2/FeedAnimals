local PurchaseLoadingConfig = {}

--[[
	The loading screen while a Robux purchase happens (PurchaseLoadingController, StarterGui.PurchaseLoading made in
	Studio): the screen dims black, three blocky squares bounce in turn and "Loading..." shows underneath. It closes
	when they cancel, or once they've paid and the reward has arrived (a notification says what it was).
]]
PurchaseLoadingConfig.FadeTime = 0.2 -- seconds to fade in / out
PurchaseLoadingConfig.DimTransparency = 0.35
PurchaseLoadingConfig.Timeout = 15 -- seconds to wait for the reward after paying before closing anyway
PurchaseLoadingConfig.BounceSpeed = 6 -- how fast the squares bounce
PurchaseLoadingConfig.BounceHeight = 0.35 -- of the squares' row height
PurchaseLoadingConfig.Text = {
	Waiting = "Loading",
	Processing = "Processing",
}

return PurchaseLoadingConfig
