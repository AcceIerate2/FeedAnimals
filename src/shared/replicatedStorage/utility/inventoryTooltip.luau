-- One mouse-following tooltip shared by Satchel and expanded inventory cards.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local RunService=game:GetService("RunService")
local C=RS.src.GameConfiguration
local Animals=require(C.Gameplay.animalsConfig)
local Eggs=require(C.Gameplay.eggsConfig)
local Weapons=require(C.Gameplay.weaponsConfig)
local Prices=require(C.Economy.sellConfig)
local Colors=require(C.General.rarityColors)
local AnimalIcons=require(C.General.animalIconsConfig)
local EggIcons=require(C.General.eggIconsConfig)
local Short=require(RS.src.utility.NumberShortner)
local SlotText=require(RS.src.utility.inventorySlotText)
local Badge=require(RS.src.utility.mutationBadge)
local Tooltip={}
local gui,panel,title,subtitle,icon,rows,border,accent
local active,follow,dataConnection
local bindings=setmetatable({},{__mode="k"})
local statIcons={
	Weight="rbxassetid://89030400120554", Food="rbxassetid://88066683912661",
	Income="rbxassetid://123906503865084", ["Sell value"]="rbxassetid://123906503865084",
	["Base damage"]="rbxassetid://101585840843592", Range="rbxassetid://89125230077129",
}

local function create(class,parent,props)
	local object=Instance.new(class)
	for key,value in props do object[key]=value end
	object.Parent=parent
	return object
end
local function label(parent,name,size)
	local l=create("TextLabel",parent,{Name=name,BackgroundTransparency=1,Font=Enum.Font.FredokaOne,TextSize=size,TextColor3=Color3.new(1,1,1),TextXAlignment=Enum.TextXAlignment.Left,TextStrokeTransparency=1,Text=""})
	create("UIStroke",l,{Thickness=1.5,Color=Color3.new(0,0,0)})
	return l
end
local function ensure()
	if gui then return end
	gui=create("ScreenGui",Players.LocalPlayer:WaitForChild("PlayerGui"),{Name="InventoryTooltip",ResetOnSpawn=false,IgnoreGuiInset=true,ScreenInsets=Enum.ScreenInsets.None,DisplayOrder=150,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
	panel=create("Frame",gui,{Name="Card",Size=UDim2.fromOffset(230,146),BackgroundColor3=Color3.fromRGB(20,29,19),BackgroundTransparency=.06,BorderSizePixel=0,Visible=false,Active=false})
	create("UIScale",panel,{Name="CompactScale",Scale=.85})
	create("UICorner",panel,{CornerRadius=UDim.new(0,7)})
	border=create("UIStroke",panel,{Thickness=1,Transparency=.35,Color=Color3.fromRGB(179,199,163)})
	accent=create("Frame",panel,{Name="Accent",Position=UDim2.fromOffset(10,0),Size=UDim2.new(1,-20,0,1),BorderSizePixel=0,BackgroundTransparency=.2,BackgroundColor3=Color3.new(1,1,1)})
	icon=create("ImageLabel",panel,{Name="Icon",Position=UDim2.fromOffset(8,8),Size=UDim2.fromOffset(44,44),BackgroundTransparency=1,ScaleType=Enum.ScaleType.Fit})
	title=label(panel,"Title",17) title.TextWrapped=true title.TextScaled=true
	create("UITextSizeConstraint",title,{MinTextSize=12,MaxTextSize=17})
	subtitle=label(panel,"Rarity",12) subtitle.Size=UDim2.fromOffset(162,16)
	create("Frame",panel,{Name="Divider",Position=UDim2.fromOffset(10,59),Size=UDim2.new(1,-20,0,1),BackgroundColor3=Color3.fromRGB(106,126,95),BackgroundTransparency=.5,BorderSizePixel=0})
	rows=create("Frame",panel,{Name="Stats",Position=UDim2.fromOffset(10,67),Size=UDim2.new(1,-20,1,-75),BackgroundTransparency=1})
	create("UIGridLayout",rows,{CellSize=UDim2.fromOffset(101,32),CellPadding=UDim2.fromOffset(8,7),SortOrder=Enum.SortOrder.LayoutOrder})
end
local function visible(slot)
	local p=slot
	while p do
		if p:IsA("GuiObject") and not p.Visible then return false end
		if p:IsA("ScreenGui") and not p.Enabled then return false end
		p=p.Parent
	end
	return slot:IsDescendantOf(Players.LocalPlayer.PlayerGui)
end
local function fill(tool)
	for _,r in rows:GetChildren() do if r:IsA("GuiObject") then r:Destroy() end end
	local data={}
	local function row(key,value,color) table.insert(data,{key,tostring(value),color}) end
	local eggId=tool:GetAttribute("EggId")
	local egg=eggId and Eggs.Eggs[eggId]
	local kind=tool:GetAttribute("AnimalId") or (egg and egg.Animal)
	local animal=kind and Animals.Animals[kind]
	local weaponId=tool:GetAttribute("WeaponId")
	local weapon=weaponId and Weapons.Get(weaponId)
	local mystery=egg and egg.Mystery
	local rarity=(animal and animal.Rarity) or (weapon and weapon.Rarity) or (mystery and egg.Rarity) or "Common"
	local tint=Colors[rarity] or Color3.new(1,1,1)
	title.Text=mystery and egg.Name.." Egg" or (animal and animal.Name or weapon and weapon.Name or tool.Name)..(egg and " Egg" or "")
	subtitle.Text=rarity
	subtitle.TextColor3=tint border.Color=tint accent.BackgroundColor3=tint
	icon.Image=(mystery and EggIcons[egg.ModelAnimal]) or (kind and (egg and EggIcons[kind] or AnimalIcons[kind])) or (weapon and weapon.Icon) or ""
	icon.Visible=icon.Image~=""
	title.Position=UDim2.fromOffset(icon.Visible and 58 or 10,8)
	title.Size=UDim2.fromOffset(icon.Visible and 140 or 188,28)
	subtitle.Position=UDim2.fromOffset(icon.Visible and 58 or 10,37)
	local mutation=SlotText.Mutation(tool)
	Badge.Set(panel,mutation)
	panel.MutationBadge.Size=UDim2.fromOffset(23,23)
	panel.MutationBadge.Position=UDim2.new(1,-5,0,7)
	if mystery then
		row("Weight","???")
		row("Grow time",tostring(egg.GrowTime).."s")
	elseif animal then
		row("Weight",Animals.WeightText(kind,tool:GetAttribute("Weight")))
		if egg then
			row("Grow time",tostring(egg.GrowTime).."s")
			row("Sell value","$"..Short(Prices.EggValue(eggId,tool:GetAttribute("Weight"))),Color3.fromRGB(112,255,66))
		else
			row("Food",tostring(math.floor(math.clamp(tool:GetAttribute("Fullness") or 0,0,1)*100)).."%",Color3.fromRGB(112,255,66))
			row("Income",Animals.IncomeText(Animals.Income(kind,tool:GetAttribute("Weight"),mutation,tool:GetAttribute("BaseWeight"))),Color3.fromRGB(112,255,66))
			row("Sell value","$"..Short(Prices.AnimalValue(kind,tool:GetAttribute("Weight"),mutation,tool:GetAttribute("BaseWeight"))),Color3.fromRGB(255,211,69))
		end
	elseif weapon then
		row("Base damage",weapon.Damage)
		row("Swing cooldown",tostring(weapon.Cooldown).."s")
		row("Range",tostring(weapon.Range).." studs")
	end
	for i,entry in data do
		local r=create("Frame",rows,{Name="Row"..i,LayoutOrder=i,BackgroundTransparency=1})
		local image=statIcons[entry[1]]
		if image then
			create("ImageLabel",r,{Name="StatIcon",BackgroundTransparency=1,Position=UDim2.fromOffset(0,5),Size=UDim2.fromOffset(23,23),Image=image,ScaleType=Enum.ScaleType.Fit})
		else
			-- Crisp scalable clock for grow time and swing cooldown.
			local clock=create("Frame",r,{Name="Clock",Position=UDim2.fromOffset(2,7),Size=UDim2.fromOffset(19,19),BackgroundColor3=Color3.fromRGB(245,220,143),BorderSizePixel=0})
			create("UICorner",clock,{CornerRadius=UDim.new(1,0)})
			create("UIStroke",clock,{Thickness=2,Color=Color3.fromRGB(22,24,20)})
			create("Frame",clock,{Position=UDim2.fromOffset(8,3),Size=UDim2.fromOffset(2,7),BackgroundColor3=Color3.fromRGB(22,24,20),BorderSizePixel=0})
			create("Frame",clock,{Position=UDim2.fromOffset(8,9),Size=UDim2.fromOffset(6,2),BackgroundColor3=Color3.fromRGB(22,24,20),BorderSizePixel=0})
		end
		local key=label(r,"Key",10) key.Position=UDim2.fromOffset(28,0) key.Size=UDim2.fromOffset(73,12) key.Text=entry[1] key.TextColor3=Color3.fromRGB(186,197,179)
		local value=label(r,"Value",15) value.Position=UDim2.fromOffset(28,12) value.Size=UDim2.fromOffset(73,20) value.Text=entry[2] value.TextColor3=entry[3] or Color3.new(1,1,1) value.TextScaled=true
		create("UITextSizeConstraint",value,{MinTextSize=10,MaxTextSize=15})
	end
	panel.Size=UDim2.fromOffset(230,75+math.ceil(#data/2)*39-7)
end
function Tooltip.Hide()
	active=nil
	if panel then panel.Visible=false end
	if follow then follow:Disconnect() follow=nil end
	if dataConnection then dataConnection:Disconnect() dataConnection=nil end
end
function Tooltip.Show(slot,tool,focused)
	Tooltip.Hide()
	if not tool or not tool:IsA("Tool") or not tool.Parent then return end
	ensure()
	active=slot
	fill(tool)
	panel.Visible=true
	dataConnection=tool.AttributeChanged:Connect(function() if active==slot then fill(tool) end end)
	local function position()
		if not tool.Parent or not visible(slot) then Tooltip.Hide() return end
		local size=workspace.CurrentCamera.ViewportSize
		local point=focused and (slot.AbsolutePosition+Vector2.new(slot.AbsoluteSize.X,0)) or UIS:GetMouseLocation()
		local width,height=panel.AbsoluteSize.X,panel.AbsoluteSize.Y
		local x,y=point.X+16,point.Y+18
		if x+width>size.X-8 then x=point.X-width-16 end
		if y+height>size.Y-8 then y=point.Y-height-12 end
		panel.Position=UDim2.fromOffset(math.clamp(x,8,math.max(8,size.X-width-8)),math.clamp(y,8,math.max(8,size.Y-height-8)))
	end
	position()
	if active then follow=RunService.RenderStepped:Connect(position) end
end
function Tooltip.Bind(slot,getTool)
	if bindings[slot] then return end
	bindings[slot]=true
	local connections={}
	local generation=0
	local function hide() generation+=1 if active==slot then Tooltip.Hide() end end
	local function hover()
		if not UIS.MouseEnabled then return end
		generation+=1 local token=generation
		task.delay(.12,function() if token==generation and slot.Parent then Tooltip.Show(slot,getTool(),false) end end)
	end
	table.insert(connections,slot.MouseEnter:Connect(hover))
	table.insert(connections,slot.MouseLeave:Connect(hide))
	table.insert(connections,slot.InputBegan:Connect(function(input)
		if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then hide() end
	end))
	table.insert(connections,slot.SelectionGained:Connect(function() Tooltip.Show(slot,getTool(),true) end))
	table.insert(connections,slot.SelectionLost:Connect(hide))
	-- Suppress Satchel's old text-only hover label without changing the Tool's metadata.
	local native=slot:FindFirstChild("ToolTip")
	if native then
		native.Visible=false
		table.insert(connections,native:GetPropertyChangedSignal("Visible"):Connect(function() if native.Visible then native.Visible=false end end))
	end
	slot.Destroying:Once(function() hide() bindings[slot]=nil for _,c in connections do c:Disconnect() end end)
end
return Tooltip
