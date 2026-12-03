-- Roblox Services
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.hotbarConfig).TouchDrag

-->
--[[
	A finger dragging across the world (not one that started on a button or the thumbstick): calls onMove with where
	it is (viewport space, like a TouchTapInWorld position) every time it moves, once it's gone StartPixels from where
	it touched down (so a tap never counts as a drag). A second finger (a pinch) stops it till they all lift.
	Returns a function that stops listening.
]]
return function(onMove: (Vector2) -> ()): () -> ()
	local finger: InputObject? = nil
	local start: Vector2? = nil
	local dragging = false
	local blocked = false -- a second finger's down: no drag till they've all lifted
	local down = 0

	local function viewport(position: Vector3): Vector2
		-- An InputObject's position leaves out the top bar; a viewport position counts it.
		local inset = GuiService:GetGuiInset()
		return Vector2.new(position.X, position.Y) + inset
	end

	local connections = {
		UserInputService.TouchStarted:Connect(function(input: InputObject, processed: boolean)
			down += 1
			if processed then
				return
			end
			if finger then
				blocked = true
				finger = nil
				return
			end
			if blocked or down > 1 then
				return
			end
			finger = input
			start = Vector2.new(input.Position.X, input.Position.Y)
			dragging = false
		end),
		UserInputService.TouchMoved:Connect(function(input: InputObject)
			if input ~= finger or not start then
				return
			end
			if not dragging and (Vector2.new(input.Position.X, input.Position.Y) - start).Magnitude < config.StartPixels then
				return
			end
			dragging = true
			onMove(viewport(input.Position))
		end),
		UserInputService.TouchEnded:Connect(function(input: InputObject)
			down = math.max(down - 1, 0)
			if input == finger then
				finger = nil
				start = nil
				dragging = false
			end
			if down == 0 then
				blocked = false
			end
		end),
	}

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end
end
