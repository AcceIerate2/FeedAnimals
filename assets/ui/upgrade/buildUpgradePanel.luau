-- One-time Studio asset builder for the Upgrade panel (Damage / Speed rows).
-- Layout from the reference screenshot, pieces from EscapeRisingLavaForAnimals' Rebirth panel,
-- copied into ServerStorage.RebirthReference first (SerializationService -> DeserializeInstancesAsync).
-- Roblox Services
local sg = game:GetService("StarterGui")
local ServerStorage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService")

-- Config
local I = {
	Upgrade = "rbxassetid://95817934337503",
	Cash = "rbxassetid://123906503865084",
	Sword = "rbxassetid://101585840843592",
	Speed = "rbxassetid://89125230077129",
}
local NEXT_COLOR = Color3.fromRGB(255, 205, 63)
local ROWS = {
	{
		Name = "Damage",
		Subtitle = "Hit harder with every swing!",
		Icon = I.Sword,
		Card = { Color3.fromRGB(255, 119, 130), Color3.fromRGB(200, 30, 60) },
		StatColor = Color3.fromRGB(255, 120, 140),
		Total = "1.32M",
		Level = { 9, 10 },
		Stat = { "x1.32", "x1.36" },
		Price = "$500M",
	},
	{
		Name = "Speed",
		Subtitle = "Run faster around the map!",
		Icon = I.Speed,
		Card = { Color3.fromRGB(87, 231, 255), Color3.fromRGB(10, 127, 216) },
		StatColor = Color3.fromRGB(90, 220, 255),
		Level = { 15, 16 },
		Stat = { "72", "76" },
		Price = "$60B",
	},
}

local reference = ServerStorage:FindFirstChild("RebirthReference")
assert(reference, "Copy Escape's Rebirth panel into ServerStorage.RebirthReference first")
local shineTemplate = reference.Header.Reflections
local content = reference.Content
local cardTemplate = content.Current
local stripTemplate = content.Current.Boost
local textTemplate = content.Current.Boost.Multiplier
local arrowTemplate = content.UpgradeArrow
local buttonTemplate = content.Actions.Rebirth
local recording = history:TryBeginRecording("CreateUpgradePanel", "Create Upgrade panel")

-- Helper Functions
local function clear(o, keep)
	for _, c in o:GetChildren() do
		if not keep[c.Name] and not c:IsA("UIStroke") and not c:IsA("UICorner") and not c:IsA("UIGradient") then
			c:Destroy()
		end
	end
end
local function text(name, parent, value, pos, size, color, align)
	local t = textTemplate:Clone()
	t.Name = name
	t.Text = value
	t.Position = pos
	t.Size = size
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.Parent = parent
	return t
end
local function icon(name, parent, image, pos, size)
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.Image = image
	i.BackgroundTransparency = 1
	i.ScaleType = Enum.ScaleType.Fit
	i.Position = pos
	i.Size = size
	i.Parent = parent
	return i
end
local function strip(name, parent, pos, size)
	local s = stripTemplate:Clone()
	s.Name = name
	clear(s, {})
	s.Position = pos
	s.Size = size
	s.Parent = parent
	return s
end
-- "Level :   9   ▶   10" line inside the dark stats strip.
local function statLine(name, parent, y, label, current, nextValue, nextColor)
	local line = Instance.new("Frame")
	line.Name = name
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromScale(0, y)
	line.Size = UDim2.fromScale(1, 0.5)
	line.Parent = parent
	-- Shorter than the values so every label is height-limited and renders at the same size.
	text("Label", line, label, UDim2.fromScale(0.02, 0.24), UDim2.fromScale(0.34, 0.52), Color3.fromRGB(200, 205, 215), Enum.TextXAlignment.Right)
	text("Current", line, current, UDim2.fromScale(0.38, 0.16), UDim2.fromScale(0.2, 0.68))
	local arrow = arrowTemplate:Clone()
	arrow.Name = "Arrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromScale(0.645, 0.5)
	arrow.Size = UDim2.fromScale(0.07, 0.6)
	arrow.ScaleType = Enum.ScaleType.Fit
	arrow.Parent = line
	text("Next", line, nextValue, UDim2.fromScale(0.71, 0.16), UDim2.fromScale(0.26, 0.68), nextColor)
	return line
end
local function squareStuds(root)
	for _, studs in root:GetDescendants() do
		if studs:IsA("ImageLabel") and studs.Name == "Studs" and studs.ScaleType == Enum.ScaleType.Tile then
			local size = studs.AbsoluteSize
			if size.X > 0 and size.Y > 0 then
				studs.TileSize = UDim2.fromScale(108 / size.X, 108 / size.Y)
			end
		end
	end
end

-->
local panels = sg:WaitForChild("Panels")
local old = panels:FindFirstChild("Upgrade")
if old then
	old:Destroy()
end

local panel = reference:Clone()
panel.Name = "Upgrade"
panel.Visible = true -- Measured on screen for squareStuds, closed at the end.
panel.Position = UDim2.fromScale(0.5, 0.5)
-- Every panel shares Escape's panel size.
panel.AspectRatio.AspectRatio = 1.5
panel.Size = UDim2.fromScale(0.538, 0.599)

-- Header
panel.Header.Gradient.Color = ColorSequence.new(Color3.fromRGB(87, 231, 255), Color3.fromRGB(6, 140, 230))
panel.Header.Title.Text = "Upgrade"
panel.Header.Icon.Image = I.Upgrade
panel.Header.Close:SetAttribute("PanelName", "Upgrade")
panel.Header.Close:SetAttribute("Type", "PanelToggler")
panel.Header.Close:AddTag("GuiButton")

-- Content
content = panel.Content
clear(content, {})

for index, data in ROWS do
	local row = cardTemplate:Clone()
	row.Name = data.Name
	clear(row, { Studs = true })
	row.Position = UDim2.fromScale(0, (index - 1) * 0.515)
	row.Size = UDim2.fromScale(1, 0.485)
	row:FindFirstChildOfClass("UIGradient").Color = ColorSequence.new(data.Card[1], data.Card[2])
	row.Parent = content
	local base = row.Studs.ZIndex

	-- Card dressing: Escape's diagonal shine and a soft inner outline like its buttons.
	local shine = shineTemplate:Clone()
	shine.ZIndex = base
	shine.Parent = row
	local inset = Instance.new("Frame")
	inset.Name = "Inset"
	inset.BackgroundTransparency = 1
	inset.Position = UDim2.fromOffset(5, 5)
	inset.Size = UDim2.new(1, -10, 1, -10)
	inset.ZIndex = base + 2
	local highlight = Instance.new("UIStroke")
	highlight.Name = "Highlight"
	highlight.Color = Color3.new(1, 1, 1)
	highlight.Transparency = 0.55
	highlight.Thickness = 2
	highlight.Parent = inset
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = inset
	inset.Parent = row

	-- Title: icon, name and subtitle.
	icon("Icon", row, data.Icon, UDim2.fromScale(0.02, 0.05), UDim2.fromScale(0.08, 0.28))
	text("Title", row, data.Name, UDim2.fromScale(0.105, 0.03), UDim2.fromScale(0.3, 0.22), nil, Enum.TextXAlignment.Left)
	text(
		"Subtitle",
		row,
		data.Subtitle,
		UDim2.fromScale(0.105, 0.235),
		UDim2.fromScale(0.4, 0.1),
		Color3.fromRGB(255, 240, 200),
		Enum.TextXAlignment.Left
	)
	if data.Total then
		local total = strip("Total", row, UDim2.fromScale(0.45, 0.07), UDim2.fromScale(0.2, 0.22))
		total.ZIndex = base + 2
		icon("Icon", total, data.Icon, UDim2.fromScale(0.04, 0.08), UDim2.fromScale(0.2, 0.84))
		text("Value", total, data.Total, UDim2.fromScale(0.26, 0.1), UDim2.fromScale(0.7, 0.8))
	end

	-- Stats
	local stats = strip("Stats", row, UDim2.fromScale(0.015, 0.37), UDim2.fromScale(0.64, 0.58))
	stats.ZIndex = base + 2
	statLine("Level", stats, 0, "Level :", tostring(data.Level[1]), tostring(data.Level[2]), NEXT_COLOR)
	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.BorderSizePixel = 0
	divider.BackgroundColor3 = Color3.new(1, 1, 1)
	divider.BackgroundTransparency = 0.8
	divider.Position = UDim2.fromScale(0.04, 0.5)
	divider.Size = UDim2.new(0.92, 0, 0, 2)
	divider.Parent = stats
	statLine("Stat", stats, 0.5, `{data.Name} :`, data.Stat[1], data.Stat[2], data.StatColor)

	-- Buy
	icon("CashIcon", row, I.Cash, UDim2.fromScale(0.69, 0.28), UDim2.fromScale(0.07, 0.24))
	local price = text(
		"Price",
		row,
		data.Price,
		UDim2.fromScale(0.765, 0.3),
		UDim2.fromScale(0.2, 0.2),
		Color3.fromRGB(89, 255, 31),
		Enum.TextXAlignment.Left
	)
	price:SetAttribute("PriceIsPlaceholder", true)
	local button = buttonTemplate:Clone()
	button.Name = "Upgrade"
	button.Position = UDim2.fromScale(0.68, 0.56)
	button.Size = UDim2.fromScale(0.3, 0.36)
	button.Label.Text = "Upgrade"
	button:SetAttribute("Type", "Action")
	button:SetAttribute("Action", "Upgrade" .. data.Name)
	button:AddTag("GuiButton")
	button.Parent = row
end

panel.Parent = panels
task.wait() -- let AbsoluteSize update
squareStuds(panel)

-- Closed state that PanelToggler animates in from.
panel.Visible = false
panel.Position = UDim2.fromScale(0.5, 1.25)
if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return { panel = panel:GetFullName(), descendants = #panel:GetDescendants() }
