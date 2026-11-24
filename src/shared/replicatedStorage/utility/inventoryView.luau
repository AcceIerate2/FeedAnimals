-- Shared by the editable Studio preview and the live inventory.
local View = {}
function View.Layout(gui, viewport, mobile, hotbarWidth)
	local canvas=gui.Canvas
	local barScale=math.min(mobile and .8 or 1,(viewport.X-40)/(mobile and 395 or 655))
	-- Match the visible slots, excluding Satchel's five-pixel padding at each end.
	local scale=(hotbarWidth or ((mobile and 385 or 645)*barScale))/890
	canvas.Scale.Scale=scale
	-- Center the panel horizontally, with its bottom just above the hotbar.
	local bottom=70*barScale+10-76*scale
	canvas.AnchorPoint=Vector2.new(.5,1)
	canvas.Position=UDim2.new(.5,-55*scale,1,-bottom)
	local bar=canvas.HotbarPreview
	bar.Size=UDim2.fromOffset(mobile and 385 or 645,60)
	bar.DefaultSize.Scale=barScale/scale
	-- Preview hotbar stays screen-centered at the bottom, independently of the panel.
	bar.Position=UDim2.fromOffset(555,560+(bottom-5)/scale)
	for _,card in bar:GetChildren() do
		if card:IsA("GuiButton") then card.Visible=not mobile or card.LayoutOrder<=6 end
	end
end
local function make(class, parent, name, props)
	local item = Instance.new(class)
	item.Name = name
	for key, value in props do item[key] = value end
	item.Parent = parent
	return item
end
local function text(parent, name, value, position, size, fontSize)
	local label=make("TextLabel", parent, name, {BackgroundTransparency=1, Position=position, Size=size, Text=value,
		Font=Enum.Font.FredokaOne, TextSize=fontSize, TextColor3=Color3.new(1,1,1), TextStrokeTransparency=1, ZIndex=3})
	make("UIStroke",label,"TextOutline",{Thickness=2,Color=Color3.new(0,0,0)})
	return label
end
local function round(item, radius)
	make("UICorner", item, "Corner", {CornerRadius=UDim.new(0,radius)})
end
local function button(parent, name, value, x, y, w, h, red)
	local panels=game:GetService("StarterGui"):FindFirstChild("Panels")
	local weapon=panels and panels:FindFirstChild("Weapon")
	local header=weapon and weapon:FindFirstChild("Header")
	local template=header and header:FindFirstChild("Close")
	if red and template then
		local b=template:Clone()
		b.Name=name b.AnchorPoint=Vector2.zero b.Position=UDim2.fromOffset(x,y) b.Size=UDim2.fromOffset(w,h) b.Visible=true
		for _,child in b:GetDescendants() do
			if child:IsA("UIAspectRatioConstraint") or child:IsA("LuaSourceContainer") then child:Destroy() end
		end
		b.Label.Text=value b.Label.TextScaled=true
		-- It's the Weapon panel's X: none of its wiring comes along.
		for attribute in b:GetAttributes() do b:SetAttribute(attribute,nil) end
		b:RemoveTag("GuiButton")
		b.Parent=parent
		return b
	end
	local b=make("TextButton",parent,name,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),Text="",BackgroundColor3=red and Color3.fromRGB(228,47,37) or Color3.fromRGB(20,32,19),BackgroundTransparency=red and 0 or .25,BorderSizePixel=0})
	round(b,8)
	if red then
		make("UIStroke",b,"Border",{Thickness=2,Color=Color3.new(0,0,0)})
		make("ImageLabel",b,"Studs",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Image="rbxassetid://87057041051629",ImageTransparency=.65,ScaleType=Enum.ScaleType.Tile,TileSize=UDim2.fromOffset(32,32)})
	end
	text(b,"Label",value,UDim2.new(),UDim2.fromScale(1,1),red and 32 or 20)
	return b
end
function View.Card(parent, name, image, caption, color)
	local card=button(parent,name,"",0,0,116,112,false)
	card.BackgroundTransparency=.35
	make("ImageLabel",card,"Icon",{BackgroundTransparency=1,Position=UDim2.fromScale(.015,-.015),Size=UDim2.fromScale(.97,.73),Image=image,ScaleType=Enum.ScaleType.Fit,ZIndex=2})
	card.Label.Position=UDim2.fromScale(.015,.64)
	card.Label.Size=UDim2.fromScale(.97,.35)
	card.Label.RichText=true
	card.Label.Text=caption
	card.Label.TextSize=20
	card.Label.TextScaled=true
	make("UITextSizeConstraint",card.Label,"TextLimit",{MinTextSize=7,MaxTextSize=18})
	card.Label.TextWrapped=true
	card.Label.TextColor3=color or Color3.new(1,1,1)
	return card
end
function View.Create(parent, preview)
	local gui=make("ScreenGui",parent,"AnimalInventory",{ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=12,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
	local canvas=make("Frame",gui,"Canvas",{AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-26),Size=UDim2.fromOffset(1000,560),BackgroundTransparency=1})
	make("UIScale",canvas,"Scale",{Scale=.8})
	local close=button(canvas,"Close","X",938,20,62,62,true)
	close:SetAttribute("Type","Action") close:SetAttribute("Action","CloseInventory") close:AddTag("GuiButton")
	for i,category in {"Animals","Eggs"} do
		local tab=button(canvas,category,category,0,94+(i-1)*100,94,92,false)
		tab.Label.Position=UDim2.fromScale(0,.69) tab.Label.Size=UDim2.fromScale(1,.29)
		make("ImageLabel",tab,"Icon",{BackgroundTransparency=1,Position=UDim2.fromScale(.16,.03),Size=UDim2.fromScale(.68,.68),Image=i==1 and "rbxassetid://104557506346648" or "rbxassetid://134349575518328",ScaleType=Enum.ScaleType.Fit})
		make("UIStroke",tab,"Selection",{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=3,Color=Color3.new(1,1,1),Enabled=i==1})
	end
	local panel=make("Frame",canvas,"Panel",{Position=UDim2.fromOffset(110,94),Size=UDim2.fromOffset(890,390),BackgroundColor3=Color3.fromRGB(20,34,16),BackgroundTransparency=.32,BorderSizePixel=0}) round(panel,8)
	local title=text(panel,"Title","All Animals",UDim2.fromOffset(16,8),UDim2.fromOffset(360,35),32) title.TextXAlignment=Enum.TextXAlignment.Left
	title.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",Enum.FontWeight.ExtraBold,Enum.FontStyle.Italic)
	local count=text(panel,"Count","Animals: 0",UDim2.fromOffset(16,44),UDim2.fromOffset(400,26),23) count.TextXAlignment=Enum.TextXAlignment.Left
	local search=make("TextBox",panel,"Search",{Position=UDim2.fromOffset(660,12),Size=UDim2.fromOffset(214,40),Text="",PlaceholderText="Search",ClearTextOnFocus=false,Font=Enum.Font.BuilderSansBold,TextSize=23,TextColor3=Color3.new(1,1,1),TextXAlignment=Enum.TextXAlignment.Left,BackgroundColor3=Color3.fromRGB(20,24,19),BackgroundTransparency=.15,BorderSizePixel=0}) round(search,8)
	make("UIPadding",search,"Padding",{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,8)})
	make("UIStroke",search,"Border",{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=2,Color=Color3.fromRGB(137,154,128),Transparency=.35})
	local list=make("ScrollingFrame",panel,"Items",{Position=UDim2.fromOffset(16,86),Size=UDim2.new(1,-32,1,-96),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=5,ScrollBarImageColor3=Color3.fromRGB(206,218,195),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
	make("UIPadding",list,"Padding",{PaddingTop=UDim.new(0,3),PaddingLeft=UDim.new(0,3),PaddingRight=UDim.new(0,7),PaddingBottom=UDim.new(0,4)})
	make("UIGridLayout",list,"Grid",{CellSize=UDim2.fromOffset(122,120),CellPadding=UDim2.fromOffset(21,18),SortOrder=Enum.SortOrder.LayoutOrder})
	local hint=text(canvas,"Hint","Select an item to equip",UDim2.fromOffset(110,465),UDim2.fromOffset(890,22),16)
	hint.Visible=false
	local bar=make("Frame",canvas,"HotbarPreview",{AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,18),Size=UDim2.fromOffset(645,60),BackgroundTransparency=1,Visible=false}) -- hidden in Studio too (the real hotbar is Satchel); set Visible to check the layout
	make("UIScale",bar,"DefaultSize",{Scale=1/canvas.Scale.Scale})
	make("UIListLayout",bar,"Layout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
	if preview then
		local icons=require(game.ReplicatedStorage.src.GameConfiguration.General.animalIconsConfig)
		local names={"Bunny","Frog","GuineaPig","Hamster","MuscovyDuck","Quokka","Snail","Turtle","Cat","Chicken","Cow","Goat"}
		local animals=require(game.ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
		local colors=require(game.ReplicatedStorage.src.GameConfiguration.General.rarityColors)
		local slotText=require(game.ReplicatedStorage.src.utility.inventorySlotText)
		local mutationBadge=require(game.ReplicatedStorage.src.utility.mutationBadge)
		local previewVariants={"Normal","Gold","Toxic","Ruby","Diamond"}
		local function caption(name)
			local animal=animals.Animals[name]
			local title,stats=slotText.Format(name,(animal and animal.Name) or name,1,"Normal",0,false)
			return title.."\n"..stats
		end
		for i,name in names do local animal=animals.Animals[name] local card=View.Card(list,name,icons[name] or "",caption(name),animal and colors[animal.Rarity]) card.LayoutOrder=i mutationBadge.Set(card,previewVariants[(i-1)%5+1]) end
		for i=1,10 do local name=names[i] local card=View.Card(bar,name,icons[name] or "",caption(name)) card.Size=UDim2.fromOffset(60,60) card.LayoutOrder=i card.Label.TextSize=12 text(card,"Number",tostring(i%10),UDim2.new(),UDim2.fromOffset(20,20),16) mutationBadge.Set(card,previewVariants[(i-1)%5+1]) end
		count.Text="Animals: 12"
		hint.Text="Studio layout preview"
		-- Keep the edit preview responsive when the Studio device changes.
		local function resizePreview()
			local camera=workspace.CurrentCamera
			if not camera or not gui.Parent then return end
			local viewport=camera.ViewportSize
			View.Layout(gui,viewport,math.min(viewport.X,viewport.Y)<500)
		end
		resizePreview()
		local connection=workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resizePreview)
		gui.Destroying:Once(function() connection:Disconnect() end)
	end
	return gui
end
return View
