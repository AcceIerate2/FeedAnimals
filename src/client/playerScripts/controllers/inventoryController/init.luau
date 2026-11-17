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

local player = Players.LocalPlayer
local Controller = Knit.CreateController({Name="InventoryController"})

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
			if not string.find(string.lower(tool.Name),query,1,true) then continue end
			local egg=eggId and Eggs.Eggs[eggId]
			local kind=animalId or (egg and egg.Animal)
			local animal=kind and Animals.Animals[kind]
			local title,stats=SlotText.ForTool(tool)
			local caption=title.."\n"..stats
			local card=View.Card(list,"Item",(eggId and EggIcons[kind] or Icons[kind]) or "",caption,animal and Colors[animal.Rarity])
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
			card.Destroying:Once(function() for _,connection in connections do connection:Disconnect() end end)
			card.InputBegan:Connect(function(input)
				if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
					self:CancelDrag()
					self.Drag={Tool=tool,Input=input,Start=Vector2.new(input.Position.X,input.Position.Y),List=list,Image=card.Icon.Image}
				end
			end)
			card.Activated:Connect(function()
				if (self.Drag and self.Drag.Moved) or os.clock()<(self.SuppressClickUntil or 0) then return end
				Satchel:ActivateTool(tool)
			end)
		end
	end
	canvas.Panel.Title.Text="All "..self.Category
	canvas.Panel.Count.Text=self.Category..": "..count
	for _,category in {"Animals","Eggs"} do canvas[category].Selection.Enabled=category==self.Category end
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
	canvas.Close.Activated:Connect(function() Satchel.OpenClose() end)
	local backpackGui=pg:WaitForChild("BackpackGui")
	local native=backpackGui:WaitForChild("Backpack"):WaitForChild("Inventory")
	hotbar=backpackGui.Backpack:WaitForChild("Hotbar")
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
		if open then self:Refresh() else self:CancelDrag() end
		fitHotbar()
	end)
	UIS.InputChanged:Connect(function(input)
		local drag=self.Drag
		if not drag then return end
		if input.UserInputType==Enum.UserInputType.MouseMovement and drag.Input.UserInputType==Enum.UserInputType.MouseButton1 then
			self:MoveDrag(UIS:GetMouseLocation())
		elseif input==drag.Input and input.UserInputType==Enum.UserInputType.Touch then
			self:MoveDrag(Vector2.new(input.Position.X,input.Position.Y))
		end
	end)
	UIS.WindowFocusReleased:Connect(function() self:CancelDrag() end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
		local drag=self.Drag
		if not drag then return end
		if input.UserInputType==Enum.UserInputType.Touch and input~=drag.Input then return end
		local position=if input.UserInputType==Enum.UserInputType.MouseButton1 then UIS:GetMouseLocation() else Vector2.new(input.Position.X,input.Position.Y)
		self:MoveDrag(position)
		self:CancelDrag()
		if not drag.Moved then return end
		self.SuppressClickUntil=os.clock()+.25
		local hotbar=backpackGui.Backpack:FindFirstChild("Hotbar")
		-- AbsolutePosition excludes the top GUI inset for Satchel's ScreenGui.
		if not backpackGui.IgnoreGuiInset then position-=GuiService:GetGuiInset() end
		if hotbar then for _,slot in hotbar:GetChildren() do
			-- Never-filled slots have no SlotTool ObjectValue yet; they are valid targets too.
			if slot:IsA("GuiObject") and slot.Visible and tonumber(slot.Name) then
				local p,s=slot.AbsolutePosition,slot.AbsoluteSize
				if position.X>=p.X and position.X<=p.X+s.X and position.Y>=p.Y and position.Y<=p.Y+s.Y then
					local index=tonumber(slot.Name)
					if index then Satchel:AssignToHotbar(drag.Tool,index) break end
				end
			end
		end end
	end)
	local queued=false
	local function changed(child)
		if not child:IsA("Tool") or queued then return end
		queued=true task.defer(function() queued=false self:Refresh() end)
	end
	local function watch(container) container.ChildAdded:Connect(changed) container.ChildRemoved:Connect(changed) end
	watch(player:WaitForChild("Backpack"))
	if player.Character then watch(player.Character) end
	player.CharacterAdded:Connect(watch)
	self:Refresh()
end
return Controller
