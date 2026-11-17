-->
-- Sizes a ScrollingFrame's canvas to exactly fit its UIListLayout's content (plus its UIPadding), and keeps it
-- fitted as cards come and go or resize. AutomaticCanvasSize miscounts aspect-locked or scale-sized cards, so it
-- cuts the last one off; this replaces it.
return function(list: ScrollingFrame): RBXScriptConnection?
	local layout = list:FindFirstChildOfClass("UIListLayout")
	if not layout then
		return nil
	end
	local padding = list:FindFirstChildOfClass("UIPadding")
	list.AutomaticCanvasSize = Enum.AutomaticSize.None
	local function fit()
		local extra = if padding then padding.PaddingTop.Offset + padding.PaddingBottom.Offset else 0
		list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + extra)
	end
	fit()
	return layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
end
