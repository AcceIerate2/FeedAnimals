-- One-time Studio asset builder for the Weapon panel.
-- Built from EscapeRisingLavaForAnimals' Trails panel, copied into ServerStorage.TrailsReference first
-- (SerializationService in the Escape place -> DeserializeInstancesAsync here).
-- Roblox Services
local sg = game:GetService("StarterGui")
local ServerStorage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService")

-- Config
local I = {
	Sword = "rbxassetid://101585840843592",
	Glove = "rbxassetid://80701160985472",
	Shoe = "rbxassetid://121595907576023",
	Bat = "rbxassetid://120956173911972",
	Hammer = "rbxassetid://94242790239095",
}
local CARD_COLORS = { -- Same gradients as Escape's trailsConfig.
	Common = ColorSequence.new(Color3.fromRGB(144, 253, 51), Color3.fromRGB(77, 194, 21)),
	Rare = ColorSequence.new(Color3.fromRGB(30, 165, 255), Color3.fromRGB(14, 95, 222)),
	Epic = ColorSequence.new(Color3.fromRGB(214, 92, 255), Color3.fromRGB(150, 30, 220)),
	Legendary = ColorSequence.new(Color3.fromRGB(255, 214, 64), Color3.fromRGB(240, 130, 20)),
}

local reference = ServerStorage:FindFirstChild("TrailsReference")
assert(reference, "Copy Escape's Trails panel into ServerStorage.TrailsReference first")
local recording = history:TryBeginRecording("CreateWeaponPanel", "Create Weapon panel")

-->
local panels = sg:FindFirstChild("Panels")
if not panels then
	panels = Instance.new("ScreenGui")
	panels.Name = "Panels"
	panels.Parent = sg
end
panels.ResetOnSpawn = false
panels.IgnoreGuiInset = true
panels.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
panels.DisplayOrder = 20
panels.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets

local old = panels:FindFirstChild("Weapon")
if old then
	old:Destroy()
end

local panel = reference:Clone()
panel.Name = "Weapon"
panel.Visible = true -- Measured on screen for squareStuds, closed at the end.
panel.Position = UDim2.fromScale(0.5, 0.5)
-- Every panel shares Escape's panel size.
panel.AspectRatio.AspectRatio = 1.5
panel.Size = UDim2.fromScale(0.538, 0.599)

-- Header
panel.Header.Gradient.Color = ColorSequence.new(Color3.fromRGB(255, 104, 104), Color3.fromRGB(214, 28, 48))
panel.Header.Title.Text = "Weapons"
panel.Header.Icon.Image = I.Sword
panel.Header.Close:SetAttribute("PanelName", "Weapon")

-- List
local list = panel.TrailList
list.Name = "WeaponList"
local template = list.Template
template.TrailName.Name = "WeaponName"
template.Multiplier.Name = "Damage"
-- Robux button sits next to Use / the cash price, like Escape's trail cards.
template.Action.Size = template.BuyCash.Size
template.BuyRobux.Label.Text = `{utf8.char(0xE002)} 16`
template.BuyRobux.Label:SetAttribute("PriceIsPlaceholder", true)
template.BuyRobux:SetAttribute("Type", "Action")
template.BuyRobux:SetAttribute("Action", "BuyWeaponRobux")
template.BuyRobux:AddTag("GuiButton")

local art = template.TrailArt
art.Name = "WeaponArt"
art.AnchorPoint = Vector2.new(0.5, 0.5)
art.Position = UDim2.fromScale(0.5, 0.42)
art.Size = UDim2.fromScale(0.8, 0.42)
art.ScaleType = Enum.ScaleType.Fit

local function fill(card, data)
	card.Gradient.Color = CARD_COLORS[data.Rarity]
	card.WeaponArt.Image = data.Art
	card.WeaponName.Text = data.Name
	card.Rarity.Text = data.Rarity
	card.Damage.Value.Text = `<font color="#69FF26">{data.Damage}</font> Damage`
	card.BuyCash.Label.Text = data.Price
	card.Action.Label.Text = "Use"
	card.Action.Visible = data.Owned
	card.BuyCash.Visible = not data.Owned
end

fill(template, { Name = "Slap", Rarity = "Common", Damage = 1, Art = I.Glove, Price = "$0", Owned = true })
template.Parent = list
template.Visible = true
panel.Parent = panels

-- Escape's stud overlays store TileSize as a fraction of the element they were drawn for, so they stretch
-- once an element is resized to another aspect ratio. Resize every tile to a square at the current viewport.
task.wait() -- let AbsoluteSize update
for _, studs in panel:GetDescendants() do
	if studs:IsA("ImageLabel") and studs.Name == "Studs" and studs.ScaleType == Enum.ScaleType.Tile then
		local size = studs.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			studs.TileSize = UDim2.fromScale(108 / size.X, 108 / size.Y)
		end
	end
end

-- Closed state that PanelToggler animates in from; the controller clones Template per weapon.
template.Visible = false
panel.Visible = false
panel.Position = UDim2.fromScale(0.5, 1.25)

if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return { panel = panel:GetFullName(), descendants = #panel:GetDescendants() }
