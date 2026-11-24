local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Knit = require(RS.src.Packages.knit)
local Satchel = require(RS.src.Packages.satchel)
local View = require(RS.src.utility.inventoryView)
local Animals = require(RS.src.GameConfiguration.Gameplay.animalsConfig)
local Eggs = require(RS.src.GameConfiguration.Gameplay.eggsConfig)
local Icons = require(RS.src.GameConfiguration.General.animalIconsConfig)
local EggIcons = require(RS.src.GameConfiguration.General.eggIconsConfig)
local Colors = require(RS.src.GameConfiguration.General.rarityColors)
local SlotText = require(RS.src.utility.inventorySlotText)
local Tooltip = require(RS.src.utility.inventoryTooltip)
local MutationBadge = require(RS.src.utility.mutationBadge)
local GamepadConfig = require(RS.src.GameConfiguration.General.gamepadConfig)
local GamepadService = game:GetService("GamepadService")

local player = Players.LocalPlayer
local Controller = Knit.CreateController({Name="InventoryController"})

-- Where a mouse or touch input is, in full-screen pixels from the very top of the window (where the drag ghost is
-- drawn: its ScreenGui ignores the top bar). Touch positions are measured from under the top bar, the mouse location
-- from the very top. NB: AbsolutePosition is ALWAYS measured from under the top bar (even in ScreenGuis that ignore
-- it), so hit tests against GUI objects take the top bar back off (see the drop below).
local function screenPosition(input)
	if input.UserInputType==Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X,input.Position.Y)+GuiService:GetGuiInset()
	end
	return UIS:GetMouseLocation()
end

function Controller:CancelDrag()
	local drag=self.Drag
	self.Drag=nil
	if drag and drag.Ghost then drag.Ghost:Destroy() end
	if drag and drag.List then drag.List.ScrollingEnabled=true end
end

function Controller:MoveDrag(position)
	local drag=self.Drag
	if not drag then return end
	drag.Position=position
	if not drag.Moved and (position-drag.Start).Magnitude<10 then return end
	drag.Moved=true
	self.SuppressClickUntil=os.clock()+.25
	Tooltip.Hide()
	if not drag.Ghost then
		drag.List.ScrollingEnabled=false
		local ghost=Instance.new("ImageLabel")
		ghost.Name="DraggedItem"
		ghost.BackgroundTransparency=1
		ghost.AnchorPoint=Vector2.new(.5,.5)
		ghost.Size=UDim2.fromOffset(58,58)
		ghost.Image=drag.Image
		ghost.ImageTransparency=.15
		ghost.ScaleType=Enum.ScaleType.Fit
		ghost.Parent=self.DragGui
		drag.Ghost=ghost
	end
	drag.Ghost.Position=UDim2.fromOffset(position.X,position.Y)
end

function Controller:Tools()
	local result = {}
	for _, parent in {player:FindFirstChild("Backpack"), player.Character} do
		if parent then for _, tool in parent:GetChildren() do
			if tool:IsA("Tool") then table.insert(result,tool) end
		end end
	end
	table.sort(result,function(a,b) return a.Name < b.Name end)
	return result
end

function Controller:Refresh()
	if not self.Gui then return end
	self:CancelDrag()
	local canvas=self.Gui.Canvas
	local list=canvas.Panel.Items
	for _, item in list:GetChildren() do if item:IsA("GuiButton") then item:Destroy() end end
	local count=0
	local query=string.lower(canvas.Panel.Search.Text)
	for _,tool in self:Tools() do
		local animalId,eggId=tool:GetAttribute("AnimalId"),tool:GetAttribute("EggId")
		if (self.Category=="Animals" and animalId and not eggId) or (self.Category=="Eggs" and eggId) then
			count+=1
			-- One place at a time: what's in the small hotbar isn't listed here too.
			if Satchel:InHotbar(tool) then continue end
			if not string.find(string.lower(tool.Name),query,1,true) then continue end
			local egg=eggId and Eggs.Eggs[eggId]
			local kind=animalId or (egg and egg.Animal)
			local animal=kind and Animals.Animals[kind]
			local title,stats=SlotText.ForTool(tool)
			local caption=title.."\n"..stats
			local rarity=(animal and animal.Rarity) or (egg and egg.Rarity)
			local image
			if eggId then image=EggIcons[Eggs.LooksLike(eggId) or ""] elseif kind then image=Icons[kind] end
			local card=View.Card(list,"Item",image or "",caption,rarity and Colors[rarity])
			card.LayoutOrder=count
			Tooltip.Bind(card,function() return tool end)
			MutationBadge.Set(card,SlotText.Mutation(tool))
			local connections={}
			local function updateText()
				local title,stats=SlotText.ForTool(tool)
				card.Label.Text=title.."\n"..stats
				MutationBadge.Set(card,SlotText.Mutation(tool))
			end
			for _,attribute in {"Weight","Fullness","Mutation"} do
				table.insert(connections,tool:GetAttributeChangedSignal(attribute):Connect(updateText))
			end
			-- The card under the controller cursor (Y adds it to the hotbar).
			table.insert(connections,card.MouseEnter:Connect(function() self.Hovered=tool end))
			table.insert(connections,card.MouseLeave:Connect(function() if self.Hovered==tool then self.Hovered=nil end end))
			card.Destroying:Once(function() for _,connection in connections do connection:Disconnect() end end)
			card.InputBegan:Connect(function(input)
				if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
					self:CancelDrag()
					self.Drag={Tool=tool,Input=input,Start=screenPosition(input),List=list,Image=card.Icon.Image}
				end
			end)
			card.Activated:Connect(function()
				if not Satchel:GetBackpackEnabled() or player:GetAttribute("FeedingUid") ~= nil then return end
				if (self.Drag and self.Drag.Moved) or os.clock()<(self.SuppressClickUntil or 0) then return end
				Satchel:ActivateTool(tool)
			end)
		end
	end
	canvas.Panel.Title.Text="All "..self.Category
	canvas.Panel.Count.Text=self.Category..": "..count
	for _,category in {"Animals","Eggs"} do canvas[category].Selection.Enabled=category==self.Category end
end

-- With a controller: puts that tool in the first empty hotbar slot (or the last slot, swapping, when they're full).
function Controller:AddToHotbar(tool)
	local hotbar=self.Hotbar
	if not tool or not hotbar or Satchel:InHotbar(tool) then return end
	local slots={}
	for _,slot in hotbar:GetChildren() do
		local index=tonumber(slot.Name)
		if slot:IsA("GuiObject") and index then table.insert(slots,{Index=index,Slot=slot}) end
	end
	table.sort(slots,function(a,b) return a.Index<b.Index end)
	if #slots==0 then return end
	local target=slots[#slots].Index
	for _,entry in slots do
		local value=entry.Slot:FindFirstChild("SlotTool")
		if not value or not value.Value then target=entry.Index break end
	end
	Satchel:AssignToHotbar(tool,target)
	self.Hovered=nil
	task.defer(function() self:Refresh() end)
end

-- With a controller connected while it's open: no X; Satchel's own hint bar (and a "Y Add To Hotbar" hint) sits
-- right on top of the expanded inventory, and the live cursor starts on its first card.
function Controller:showControllerHints(open)
	local canvas=self.Gui.Canvas
	local controller=open and UIS.GamepadEnabled
	canvas.Close.Visible=not controller
	local main=self.BackpackGui and self.BackpackGui:FindFirstChild("Backpack")
	local hints=main and main:FindFirstChild("GamepadHintsFrame")
	if not hints then return end
	if not controller then return end
	if not hints:FindFirstChild("AddToHotbarHint") then
		local template=hints:FindFirstChild("HintFrame")
		if template then
			local hint=template:Clone()
			hint.Name="AddToHotbarHint"
			hint.LayoutOrder=99
			for _,child in hint:GetDescendants() do
				if child:IsA("ImageLabel") then child.Image=UIS:GetImageForKeyCode(GamepadConfig.AddToHotbar.Key) end
				if child:IsA("TextLabel") then child.Text=GamepadConfig.AddToHotbar.Text end
			end
			hint.Parent=hints
		end
	end
	-- Flush on top of the panel, from the left of the tabs to the panel's right edge (AbsolutePositions are all in the
	-- same space, so they line up).
	local panel=canvas.Panel
	local left=math.min(canvas.Animals.AbsolutePosition.X,panel.AbsolutePosition.X)
	local right=panel.AbsolutePosition.X+panel.AbsoluteSize.X
	local height=hints.AbsoluteSize.Y
	hints.Size=UDim2.fromOffset(right-left,height)
	hints.Position=UDim2.fromOffset(left-main.AbsolutePosition.X,panel.AbsolutePosition.Y-main.AbsolutePosition.Y-height-GamepadConfig.HintGap)
	hints.Visible=true
end

-- The inventory's X (an Action button: CloseInventory).
function Controller:Close()
	if Satchel:IsOpened() then Satchel.OpenClose() end
end

function Controller:KnitStart()
	self.Category="Animals"
	local pg=player:WaitForChild("PlayerGui")
	self.DragGui=Instance.new("ScreenGui")
	self.DragGui.Name="InventoryDrag"
	self.DragGui.IgnoreGuiInset=true
	self.DragGui.ScreenInsets=Enum.ScreenInsets.None
	self.DragGui.ResetOnSpawn=false
	self.DragGui.DisplayOrder=160
	self.DragGui.Parent=pg
	self.Gui=pg:FindFirstChild("AnimalInventory") or View.Create(pg,false)
	self.Gui.DisplayOrder=125 -- Keep interactive cards above Satchel's invisible inventory frame.
	self.Gui.Enabled=false
	self.Gui.Canvas.HotbarPreview.Visible=false
	local canvas=self.Gui.Canvas
	local hotbar, fitScale
	local function fitHotbar()
		if not hotbar then return end
		local camera=workspace.CurrentCamera
		if not camera then return end
		-- Preserve Satchel's default size; only shrink when a narrow screen needs it.
		local mobile=UIS.TouchEnabled and math.min(camera.ViewportSize.X,camera.ViewportSize.Y)<500
		local scale=math.min(mobile and .8 or 1,math.max(1,camera.ViewportSize.X-40)/math.max(1,hotbar.Size.X.Offset))
		fitScale.Scale=scale
		hotbar.AnchorPoint=Vector2.zero
		hotbar.Position=UDim2.new(.5,-hotbar.Size.X.Offset*scale/2,1,-hotbar.Size.Y.Offset*scale)
		View.Layout(self.Gui,camera.ViewportSize,mobile,(hotbar.Size.X.Offset-10)*scale)
	end
	local function resize()
		local camera=workspace.CurrentCamera
		if camera then View.Layout(self.Gui,camera.ViewportSize,UIS.TouchEnabled and math.min(camera.ViewportSize.X,camera.ViewportSize.Y)<500) end
		fitHotbar()
	end
	resize()
	if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
	for _,category in {"Animals","Eggs"} do canvas[category].Activated:Connect(function() self.Category=category self:Refresh() end) end
	canvas.Panel.Search:GetPropertyChangedSignal("Text"):Connect(function() self:Refresh() end)
	local backpackGui=pg:WaitForChild("BackpackGui")
	local native=backpackGui:WaitForChild("Backpack"):WaitForChild("Inventory")
	hotbar=backpackGui.Backpack:WaitForChild("Hotbar")
	self.Hotbar=hotbar
	self.BackpackGui=backpackGui
	-- Y adds the card under the controller cursor to the hotbar.
	UIS.InputBegan:Connect(function(input)
		if input.KeyCode==GamepadConfig.AddToHotbar.Key and Satchel:IsOpened() and self.Hovered then
			self:AddToHotbar(self.Hovered)
		end
	end)
	fitScale=Instance.new("UIScale") fitScale.Name="ScreenFit" fitScale.Parent=hotbar
	fitHotbar()
	hotbar:GetPropertyChangedSignal("Size"):Connect(fitHotbar)
	-- Keep the native frame for Satchel's open state and drag handling, hide its presentation.
	native.BackgroundTransparency=1
	native.Active=false
	for _,child in native:GetChildren() do if child:IsA("GuiObject") then
		child.Visible=false
		child:GetPropertyChangedSignal("Visible"):Connect(function() if child.Visible then child.Visible=false end end)
	end end
	Satchel.StateChanged.Event:Connect(function(open)
		native.Active=false
		self.Gui.Enabled=open
		for _,child in native:GetChildren() do if child:IsA("GuiObject") then child.Visible=false end end
		if open then
			self:Refresh()
			-- With a controller: Satchel's hints on top.
			task.defer(function()
				self:showControllerHints(true)
			end)
		else
			self:CancelDrag()
			self:showControllerHints(false)
			self.Hovered=nil
			Tooltip.Hide()
		end
		fitHotbar()
	end)
	UIS.InputChanged:Connect(function(input)
		local drag=self.Drag
		if not drag then return end
		if input.UserInputType==Enum.UserInputType.MouseMovement and drag.Input.UserInputType==Enum.UserInputType.MouseButton1 then
			self:MoveDrag(UIS:GetMouseLocation())
		elseif input==drag.Input and input.UserInputType==Enum.UserInputType.Touch then
			self:MoveDrag(screenPosition(input))
		end
	end)
	UIS.WindowFocusReleased:Connect(function() self:CancelDrag() end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
		local drag=self.Drag
		if not drag then return end
		if input.UserInputType==Enum.UserInputType.Touch and input~=drag.Input then return end
		local position=screenPosition(input)
		self:MoveDrag(position)
		self:CancelDrag()
		if not drag.Moved then return end
		self.SuppressClickUntil=os.clock()+.25
		local hotbar=backpackGui.Backpack:FindFirstChild("Hotbar")
		-- Into the space AbsolutePosition uses (always from under the top bar, even though Satchel's ScreenGui ignores
		-- it): this was what made every drop land a top bar too low and miss the slot.
		position-=GuiService:GetGuiInset()
		if hotbar then for _,slot in hotbar:GetChildren() do
			-- Never-filled slots have no SlotTool ObjectValue yet; they are valid targets too.
			if slot:IsA("GuiObject") and slot.Visible and tonumber(slot.Name) then
				local p,s=slot.AbsolutePosition,slot.AbsoluteSize
				if position.X>=p.X and position.X<=p.X+s.X and position.Y>=p.Y and position.Y<=p.Y+s.Y then
					local index=tonumber(slot.Name)
					if index then
						Satchel:AssignToHotbar(drag.Tool,index)
						task.defer(function() self:Refresh() end) -- it's in the hotbar now: off this list
						break
					end
				end
			end
		end end
	end)
	local queued=false
	local function refreshSoon()
		if queued then return end
		queued=true task.defer(function() queued=false self:Refresh() end)
	end
	local function changed(child)
		if child:IsA("Tool") then refreshSoon() end
	end
	-- Anything moving in or out of a hotbar slot (Satchel's own drags too) changes what this list shows.
	local function watchSlot(slot)
		if not slot:IsA("GuiObject") or not tonumber(slot.Name) then return end
		local function bind(value) if value:IsA("ObjectValue") and value.Name=="SlotTool" then value.Changed:Connect(function() if self.Gui.Enabled then refreshSoon() end end) end end
		for _,child in slot:GetChildren() do bind(child) end
		slot.ChildAdded:Connect(bind)
	end
	for _,slot in hotbar:GetChildren() do watchSlot(slot) end
	hotbar.ChildAdded:Connect(watchSlot)
	local function watch(container) container.ChildAdded:Connect(changed) container.ChildRemoved:Connect(changed) end
	watch(player:WaitForChild("Backpack"))
	if player.Character then watch(player.Character) end
	player.CharacterAdded:Connect(watch)
	self:Refresh()
end
return Controller
