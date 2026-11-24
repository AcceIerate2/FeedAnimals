-->
-- Sizes a ScrollingFrame's canvas to exactly fit its content (plus its UIPadding), and keeps it fitted as cards
-- come and go or resize. AutomaticCanvasSize miscounts aspect-locked or scale-sized cards, so it cuts the last one
-- off; this replaces it.
--
-- The height is measured from where the last visible card really ends (not just the layout's content size), and
-- corrected for any scaling above the frame (a UIScale makes on-screen pixels differ from canvas pixels, which
-- left the canvas short and the bottom cards unreachable).
return function(list: ScrollingFrame): RBXScriptConnection?
	local layout = list:FindFirstChildOfClass("UIListLayout")
	if not layout then
		return nil
	end
	local padding = list:FindFirstChildOfClass("UIPadding")
	list.AutomaticCanvasSize = Enum.AutomaticSize.None

	-- Screen pixels per canvas pixel (1 unless something above the frame is scaled).
	local function screenScale(): number
		local offset = list.CanvasSize.Y.Offset
		if offset > list.AbsoluteWindowSize.Y and list.AbsoluteCanvasSize.Y > 0 then
			return list.AbsoluteCanvasSize.Y / offset
		end
		return 1
	end

	-- On-screen height of everything in the canvas, top to the bottom of the lowest visible card.
	local function contentHeight(scale: number): number
		local canvasTop = list.AbsolutePosition.Y - list.CanvasPosition.Y * scale
		local bottom = layout.AbsoluteContentSize.Y
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				bottom = math.max(bottom, child.AbsolutePosition.Y + child.AbsoluteSize.Y - canvasTop)
			end
		end
		return bottom
	end

	local fitting = false
	local function fit()
		if fitting then
			return
		end
		fitting = true
		local extra = if padding then padding.PaddingTop.Offset + padding.PaddingBottom.Offset else 0
		local scale = screenScale()
		list.CanvasSize = UDim2.fromOffset(0, math.ceil(contentHeight(scale) / scale + extra))
		fitting = false
	end

	fit()
	task.defer(fit) -- once more after the first layout pass (and once the scale can be measured)
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	list:GetPropertyChangedSignal("Visible"):Connect(fit)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:GetPropertyChangedSignal("Visible"):Connect(fit)
		end
	end
	return layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
end
