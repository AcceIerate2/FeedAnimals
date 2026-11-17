-- Rebuild the index from the preserved reference styling. Run in Studio Edit.
local sg = game:GetService("StarterGui")
local reference = assert(game.ServerStorage:FindFirstChild("IndexReference"), "IndexReference is missing")
local panel = reference:Clone()
local standard = sg.Panels.Weapon
panel.Name = "Index"
panel.AnchorPoint = standard.AnchorPoint
panel.Size = standard.Size
panel.AspectRatio.AspectRatio = standard.AspectRatio.AspectRatio
panel.Header:Destroy()
local header = standard.Header:Clone()
header.Parent = panel
panel.Header.Title.Text = "Pet Index"
panel.Header.Gradient.Color = ColorSequence.new(Color3.fromRGB(87,231,255), Color3.fromRGB(6,164,237))
panel.Header.Icon.Image = "rbxassetid://106950246946030"
local collection = panel.Collection
collection.AutomaticCanvasSize = Enum.AutomaticSize.Y
collection.CanvasSize = UDim2.new()
collection.ScrollingDirection = Enum.ScrollingDirection.Y
collection.ScrollBarThickness = 6
collection.BiomeLayout.Padding = UDim.new(0, 12)
local row = collection.Forest
row.Name = "ZoneTemplate"
row.Visible = false
row.BiomeAspectRatio:Destroy()
row.Size = UDim2.new(1, -10, 0, 300)
row.Biome.ForestPreview.Name = "ZoneArt"
row.Biome.ZoneArt.ScaleType = Enum.ScaleType.Crop
local tile = row.Pets.Pet1
tile.Name = "Template"
tile.Visible = false
for _,child in row.Pets:GetChildren() do
 if child:IsA("GuiObject") and child ~= tile then child:Destroy() end
end
tile.PetPreview.WorldModel:ClearAllChildren()
for _,child in tile.PetPreview:GetChildren() do if child:IsA("Camera") then child:Destroy() end end
local gradient = tile:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
gradient.Name = "Gradient"
gradient.Rotation = 90
gradient.Parent = tile
tile.BackgroundColor3 = Color3.new(1,1,1)
tile.AutoButtonColor = false
tile.Text = ""
row.BiomeProgress.Fill.Size = UDim2.fromScale(0,1)
row.BiomeProgress.Count.Text = "0/0"
-- No weapon ornament on the completion bar.
for _,child in row.BiomeProgress:GetChildren() do
 if child:IsA("ImageLabel") or child:IsA("ImageButton") then child:Destroy() end
end
panel.SelectedPet.PetPreview.WorldModel:ClearAllChildren()
panel.SelectedPet.PetName.Text = "???"
panel.SelectedPet.Rarity.Text = ""
panel.SelectedPet.CashPerSecond.Text = ""
panel.TotalProgress.Count.Text = "Unlocked: 0/0"
panel.TotalProgress.Count.TextScaled = true
panel.TotalProgress.Count.TextLimit.MaxTextSize = 80
panel.TotalProgress.Active = false
panel.TotalProgress.AutoButtonColor = false
panel.TotalProgress.Gradient.Color = ColorSequence.new(Color3.fromRGB(17,17,23))
panel.TotalProgress.Studs.Visible = false
-- This is a counter, not a raised button: remove its inherited bevel and inner border.
for _,name in { "Depth3D", "Inset", "ButtonReflections" } do
 local decoration = panel.TotalProgress:FindFirstChild(name)
 if decoration then decoration:Destroy() end
end
local bookBacking = Instance.new("Frame")
bookBacking.Name = "BookBacking"
bookBacking.BorderSizePixel = 0
bookBacking.BackgroundColor3 = Color3.fromRGB(30,155,235)
bookBacking.Size = UDim2.fromScale(0.15,1)
bookBacking.ZIndex = panel.TotalProgress.ZIndex + 1
bookBacking.Parent = panel.TotalProgress
panel.TotalProgress.Book.ZIndex = bookBacking.ZIndex + 1
panel.SelectedPet.Sunburst.Visible = false
local close = panel.Header.Close
close:SetAttribute("PanelName", "Index")
-- One-time rewards are validated and paid by IndexService.
local info = panel.Rewards
info.Title.Text = "Rewards:"
info.Speed.Name = "Fruits"
info.Fruits.Icon.Image = "rbxassetid://88066683912661"
info.Cash.Value.Text = "$500"
info.Fruits.Value.Text = "+100"
info.Claim.Label.Text = "UNDISCOVERED"
info.Claim.BackgroundColor3 = Color3.new(1,1,1)
info.Claim.AutoButtonColor = false
for _,o in panel:GetDescendants() do
 if o:IsA("LuaSourceContainer") then o:Destroy()
 elseif o:IsA("ImageLabel") and o.Name == "Studs" and not o:IsDescendantOf(header) then
  o.TileSize = UDim2.fromOffset(108,108)
 end
end
local old = sg.Panels:FindFirstChild("Index")
if old then old:Destroy() end
panel.Visible = false
panel.Position = standard.Position
panel.Parent = sg.Panels
return "Index layout rebuilt"
