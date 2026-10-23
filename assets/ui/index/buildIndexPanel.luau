-- One-time Studio asset builder for the Index panel.
-- Layout from the reference screenshot (header + a 4-column grid of tiles); pieces from
-- EscapeRisingLavaForAnimals' Index, copied into ServerStorage.IndexReference first
-- (SerializationService -> DeserializeInstancesAsync). An IndexController clones Template per mosquito.
-- Roblox Services
local sg = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService")

-- Config
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local I = {
	Index = "rbxassetid://106950246946030",
}
local HEADER = ColorSequence.new(Color3.fromRGB(87, 231, 255), Color3.fromRGB(6, 164, 237)) -- Matches the HUD Index button.
local COLUMNS = 4
local SILHOUETTE = Color3.fromRGB(12, 12, 16)
-- Placeholder entries so the layout can be reviewed; the previews are Escape's animals until mosquito models exist.
local SAMPLES = {
	{ Name = "Nerd Mosquito", Rarity = "Common", Discovered = false },
	{ Name = "Nerd Mosquito", Rarity = "Common", Discovered = true },
	{ Name = "Blood Mosquito", Rarity = "Common", Discovered = true },
	{ Name = "Clown Mosquito", Rarity = "Common", Discovered = false },
	{ Name = "Jungle Mosquito", Rarity = "Uncommon", Discovered = false },
	{ Name = "Spiky Mosquito", Rarity = "Uncommon", Discovered = false },
	{ Name = "Blue Mosquito", Rarity = "Uncommon", Discovered = true },
	{ Name = "Glowing Mosquito", Rarity = "Uncommon", Discovered = true },
}

local reference = ServerStorage:FindFirstChild("IndexReference")
assert(reference, "Copy Escape's Index into ServerStorage.IndexReference first")
local recording = history:TryBeginRecording("CreateIndexPanel", "Create Index panel")

-- Helper Functions
-- Light at the top fading into the rarity colour, like the reference tiles.
local function rarityGradient(rarity: string): ColorSequence
	local color = rarityColors[rarity] or rarityColors.Common
	return ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.45), color:Lerp(Color3.new(0, 0, 0), 0.08))
end
local function setDiscovered(tile, discovered: boolean)
	tile:SetAttribute("Discovered", discovered)
	if not discovered then
		tile.PetName.Text = "???"
		local world = tile.PetPreview:FindFirstChildOfClass("WorldModel")
		for _, part in if world then world:GetDescendants() else {} do
			if part:IsA("BasePart") then
				part.Color = SILHOUETTE
				part.Material = Enum.Material.SmoothPlastic
			elseif part:IsA("Decal") or part:IsA("Texture") then
				part.Transparency = 1
			end
		end
	end
end
local function fill(tile, data, layoutOrder)
	tile.Name = data.Name:gsub("%s", "")
	tile.LayoutOrder = layoutOrder
	tile:SetAttribute("PetName", data.Name)
	tile:SetAttribute("Rarity", data.Rarity)
	tile.Gradient.Color = rarityGradient(data.Rarity)
	tile.PetName.Text = data.Name
	setDiscovered(tile, data.Discovered)
end

-->
local panels = sg:WaitForChild("Panels")
local old = panels:FindFirstChild("Index")
if old then
	old:Destroy()
end

local panel = reference:Clone()
panel.Name = "Index"
panel.Visible = true -- Measured on screen for squareStuds, closed at the end.
panel.Position = UDim2.fromScale(0.5, 0.5)
-- Every panel shares Escape's panel size.
panel.AspectRatio.AspectRatio = 1.5
panel.Size = UDim2.fromScale(0.538, 0.599)
panel.SelectedPet:Destroy()
panel.Rewards:Destroy()
panel.TotalProgress:Destroy()

panel.Header.Gradient.Color = HEADER
panel.Header.Title.Text = "Index"
panel.Header.Icon.Image = I.Index

-- Collection: one full-width grid instead of Escape's biome sections.
local collection = panel.Collection
local escapeTiles = collection.Forest.Pets
local tileTemplate = escapeTiles.Pet1
tileTemplate.Parent = nil
local previews = {}
for i = 1, 8 do
	local escapeTile = escapeTiles:FindFirstChild("Pet" .. i)
	if escapeTile and escapeTile:GetAttribute("Discovered") then
		table.insert(previews, escapeTile.PetPreview)
	end
end
table.insert(previews, 1, tileTemplate.PetPreview)
for _, child in collection:GetChildren() do
	if not child:IsA("UIPadding") then
		child.Parent = nil
	end
end
collection.Position = UDim2.fromScale(0.018, 0.179)
collection.Size = UDim2.fromScale(0.964, 0.795)
collection.CanvasSize = UDim2.new()
collection.AutomaticCanvasSize = Enum.AutomaticSize.Y
collection.ScrollingDirection = Enum.ScrollingDirection.Y

local padding = collection:FindFirstChildOfClass("UIPadding") or Instance.new("UIPadding")
padding.PaddingTop = UDim.new(0, 8)
padding.PaddingBottom = UDim.new(0, 12)
padding.PaddingLeft = UDim.new(0, 8)
padding.PaddingRight = UDim.new(0, 16)
padding.Parent = collection
local grid = Instance.new("UIGridLayout")
grid.Name = "Grid"
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.CellPadding = UDim2.new(0.02, 0, 0, 10)
grid.CellSize = UDim2.fromScale((1 - 0.02 * (COLUMNS - 1)) / COLUMNS, 0)
grid.FillDirectionMaxCells = COLUMNS
grid.Parent = collection
local square = Instance.new("UIAspectRatioConstraint")
square.AspectRatio = 1
square.AspectType = Enum.AspectType.ScaleWithParentSize -- Size from the column width; the canvas height grows to fit.
square.DominantAxis = Enum.DominantAxis.Width
square.Parent = grid

-- Tile: Escape's index tile with a rarity gradient and the name along the bottom.
local template = tileTemplate:Clone()
template.Name = "Template"
template.BackgroundColor3 = Color3.new(1, 1, 1)
local corner = template:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.08, 0)
corner.Parent = template
local gradient = Instance.new("UIGradient")
gradient.Name = "Gradient"
gradient.Rotation = 90
gradient.Parent = template
template.PetPreview.Position = UDim2.fromScale(0.04, 0.02)
template.PetPreview.Size = UDim2.fromScale(0.92, 0.8)
template.PetName.AnchorPoint = Vector2.new(0.5, 1)
template.PetName.Position = UDim2.fromScale(0.5, 0.96)
template.PetName.Size = UDim2.fromScale(0.94, 0.2)
template.PetName.ZIndex = template.PetPreview.ZIndex + 1

for index, data in SAMPLES do
	local tile = template:Clone()
	local preview = previews[(index - 1) % #previews + 1]:Clone()
	preview.Position = template.PetPreview.Position
	preview.Size = template.PetPreview.Size
	tile.PetPreview:Destroy()
	preview.Parent = tile
	fill(tile, data, index)
	tile.Parent = collection
end
fill(template, { Name = "Template", Rarity = "Common", Discovered = true }, 0)
template.Name = "Template"
template.Visible = false
template.Parent = collection

panel.Parent = panels
task.wait() -- let AbsoluteSize update
for _, studs in panel:GetDescendants() do
	if studs:IsA("ImageLabel") and studs.Name == "Studs" and studs.ScaleType == Enum.ScaleType.Tile then
		local size = studs.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			studs.TileSize = UDim2.fromScale(108 / size.X, 108 / size.Y)
		end
	end
end

-- Closed state that PanelToggler animates in from.
panel.Visible = false
panel.Position = UDim2.fromScale(0.5, 1.25)
if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return { panel = panel:GetFullName(), descendants = #panel:GetDescendants() }
