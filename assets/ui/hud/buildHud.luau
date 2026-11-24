-- One-time Studio asset builder for the HUD, laid out like the reference screenshot.
-- Built from EscapeRisingLavaForAnimals' Hud, copied into ServerStorage.HudReference first
-- (SerializationService in the Escape place -> DeserializeInstancesAsync here).
-- Roblox Services
local sg = game:GetService("StarterGui")
local ServerStorage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService")

-- Config
local I = {
	Heart = "rbxassetid://95671968467036",
	Shop = "rbxassetid://89918664389001",
	Index = "rbxassetid://106950246946030",
	Egg = "rbxassetid://76825504541288",
	Bee = "rbxassetid://106402586612397",
}
local STYLE = { -- { gradient top, gradient bottom, depth }
	Green = { Color3.fromRGB(163, 255, 49), Color3.fromRGB(64, 183, 13), Color3.fromRGB(27, 120, 1) },
	Honey = { Color3.fromRGB(255, 200, 0), Color3.fromRGB(183, 101, 0), Color3.fromRGB(110, 60, 0) },
	Blue = { Color3.fromRGB(87, 231, 255), Color3.fromRGB(6, 164, 237), Color3.fromRGB(3, 88, 150) },
	Red = { Color3.fromRGB(255, 119, 130), Color3.fromRGB(242, 40, 72), Color3.fromRGB(150, 19, 49) },
	Stone = { Color3.fromRGB(196, 202, 212), Color3.fromRGB(128, 136, 150), Color3.fromRGB(70, 76, 88) },
}
local INK = Color3.fromRGB(17, 19, 25)

local reference = ServerStorage:FindFirstChild("HudReference")
assert(reference, "Copy Escape's Hud into ServerStorage.HudReference first")
local squareTemplate = reference.RightMenu.Eggs
local labelTemplate = reference.LeftMenu.Shop.Label
local recording = history:TryBeginRecording("CreateHud", "Create HUD")

-- Helper Functions
local function create(class, name, parent, props)
	local o = Instance.new(class)
	o.Name = name
	for k, v in props or {} do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function setStyle(button, style)
	button.Gradient.Color = ColorSequence.new(style[1], style[2])
	button.Depth3D.BackgroundColor3 = style[3]
	button.Depth3D.SquareTop.BackgroundColor3 = style[3]
end
-- Sizes are in screen-height units (RelativeYY) so the HUD keeps its proportions on any aspect ratio.
local function place(o, anchor, pos, size)
	o.AnchorPoint = anchor
	o.Position = pos
	o.Size = size
	o.SizeConstraint = Enum.SizeConstraint.RelativeYY
end
local function label(name, parent, text, pos, size)
	local t = labelTemplate:Clone()
	t.Name = name
	t.Text = text
	t.Position = pos
	t.Size = size
	t.TextXAlignment = Enum.TextXAlignment.Center
	t.TextLimit.MaxTextSize = 100
	t.Parent = parent
	return t
end
-- Escape's stud overlays store TileSize as a fraction of the element they were drawn for, so they stretch
-- once an element is reused at another aspect ratio. Resize every tile to a square at the current viewport;
-- every element is aspect-locked, so the tiles stay square on any screen.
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
-- Escape's inner highlight is sized for its wide buttons; this keeps the same margin on every side.
-- aspect = plate width / height.
local function inset(plate, aspect)
	local margin = 0.05
	local depth = plate.Depth3D.Size.Y.Scale
	local mx = margin / aspect
	for _, name in { "Inset", "ButtonReflections" } do
		plate[name].Position = UDim2.fromScale(mx, margin)
		plate[name].Size = UDim2.fromScale(1 - 2 * mx, 1 - depth - 2 * margin)
	end
end
local function icon(name, parent, image, pos, size)
	return create("ImageLabel", name, parent, {
		Image = image,
		Position = pos,
		Size = size,
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
	})
end
local function stripButton(button)
	for _, tag in button:GetTags() do
		button:RemoveTag(tag)
	end
	for key in button:GetAttributes() do
		if not key:match("^Pre") and key ~= "DepthPx" then
			button:SetAttribute(key, nil)
		end
	end
end
-- Square menu button: icon on top, name inside the face underneath.
local function squareButton(name, parent, text, image, style, attributes, anchor, pos)
	local b = squareTemplate:Clone()
	b.Name = name
	stripButton(b)
	place(b, anchor, pos, UDim2.fromScale(0.105, 0.105))
	setStyle(b, style)
	inset(b, 1)
	b.Icon.Image = image
	b.Icon.Position = UDim2.fromScale(0.13, 0.06)
	b.Icon.Size = UDim2.fromScale(0.74, 0.54)
	local l = label("Label", b, text, UDim2.fromScale(0.04, 0.58), UDim2.fromScale(0.92, 0.28))
	l.ZIndex = b.Icon.ZIndex + 1
	for key, value in attributes do
		b:SetAttribute(key, value)
	end
	b:AddTag("GuiButton")
	b:AddTag("Button3D")
	b.Parent = parent
	return b
end

-->
local old = sg:FindFirstChild("Hud")
if old then
	old:Destroy()
end
local hud = create("ScreenGui", "Hud", nil, {
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 5,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
})

-- Cash counter: Escape's green cash text, top centre.
local cash = reference.Counters.Cash.Value:Clone()
cash.Name = "Cash"
cash.Text = "$0"
cash.AnchorPoint = Vector2.new(0.5, 0)
cash.Position = UDim2.fromScale(0.5, 0.025)
cash.Size = UDim2.fromScale(0.169, 0.0975)
cash.TextXAlignment = Enum.TextXAlignment.Center
cash.TextLimit.MaxTextSize = 100
cash.Parent = hud

-- Menus: both columns share the same rows.
local MENU_TOP, MENU_STEP = 0.4325, 0.125

-- Left menu
squareButton(
	"Shop",
	hud,
	"Shop",
	I.Shop,
	STYLE.Green,
	{ Type = "PanelToggler", PanelName = "Shop" },
	Vector2.new(0, 0.5),
	UDim2.fromScale(0.012, MENU_TOP)
)
squareButton(
	"Index",
	hud,
	"Index",
	I.Index,
	STYLE.Blue,
	{ Type = "PanelToggler", PanelName = "Index" },
	Vector2.new(0, 0.5),
	UDim2.fromScale(0.012, MENU_TOP + MENU_STEP)
)

-- Right menu
squareButton(
	"Bees",
	hud,
	"Bees",
	I.Bee,
	STYLE.Red,
	{ Type = "Action", Action = "OpenBees" },
	Vector2.new(1, 0.5),
	UDim2.fromScale(0.988, MENU_TOP)
)
squareButton(
	"Eggs",
	hud,
	"Eggs",
	I.Egg,
	STYLE.Honey,
	{ Type = "Action", Action = "OpenEggs" },
	Vector2.new(1, 0.5),
	UDim2.fromScale(0.988, MENU_TOP + MENU_STEP)
)

-- Safe zone sign hanging from the top-right.
local sign = create("Frame", "SafeZone", hud, { BackgroundTransparency = 1 })
place(sign, Vector2.new(1, 0), UDim2.fromScale(0.95, 0), UDim2.fromScale(0.25, 0.135))
for i, x in { 0.2, 0.8 } do
	local chain = create("Frame", "Chain" .. i, sign, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(x, 0),
		Size = UDim2.fromScale(0.03, 0.4),
		BackgroundColor3 = Color3.fromRGB(60, 64, 74),
		BorderSizePixel = 0,
	})
	create("UIStroke", "Outline", chain, { Thickness = 2, Color = INK })
end
local board = squareTemplate:Clone()
board.Name = "Board"
stripButton(board)
board.Active = false
board.AutoButtonColor = false
board.AnchorPoint = Vector2.new(0, 1)
board.Position = UDim2.fromScale(0, 1)
board.Size = UDim2.fromScale(1, 0.7)
setStyle(board, STYLE.Stone)
inset(board, 0.25 / (0.135 * 0.7))
board.Icon:Destroy()
label("Text", board, "Safe Zone", UDim2.fromScale(0.07, 0.14), UDim2.fromScale(0.86, 0.62))
board.Parent = sign

-- Bottom-left stats
local stats = create("Frame", "Stats", hud, { BackgroundTransparency = 1 })
place(stats, Vector2.new(0, 1), UDim2.fromScale(0.012, 0.985), UDim2.fromScale(0.34, 0.22))

-- x2 Fruit dev product: Escape's StopLava button (Robux price, spinning rays, icon button, label).
-- (Now moved in Studio to the right-hand column above Animals, as Hud.FruitBoost with the apple icon.)
local boost = reference.LavaHud.Actions.StopLava:Clone()
boost.Name = "FruitBoost"
boost.AnchorPoint = Vector2.new(0, 0)
boost.Position = UDim2.fromScale(0.07, -0.3)
boost.Size = UDim2.fromScale(0.36, 0.95)
boost.Price.Text = `{utf8.char(0xE002)} 3`
boost.Price:SetAttribute("PriceIsPlaceholder", true)
boost.Price.Position = UDim2.fromScale(0.5, 0.047)
boost.Price.Size = UDim2.fromScale(1.2, 0.155)
boost.Rays.Position = UDim2.fromScale(0.5, 0.48)
boost.Rays.Size = UDim2.fromScale(1.6, 1.6)
boost.Rays.ImageTransparency = 0.5
boost.Rays.ImageColor3 = Color3.new(1, 1, 1)
boost.Rays:AddTag("SpinningRays")
boost.Button.Image = I.Heart
boost.Button.Position = UDim2.fromScale(0.5, 0.48)
boost.Button.Size = UDim2.fromScale(0.95, 0.62)
boost.Button:SetAttribute("Action", "BuyFruitBoost")
boost.Label.Text = "x2"
boost.Label.Position = UDim2.fromScale(0.533, 0.803)
boost.Label.Size = UDim2.fromScale(1.472, 0.359)
boost.Parent = stats

local health = create("Frame", "Health", stats, {
	BackgroundTransparency = 1,
	Position = UDim2.fromScale(0, 0.68),
	Size = UDim2.fromScale(1, 0.3),
})
icon("Icon", health, I.Heart, UDim2.fromScale(0, 0), UDim2.fromScale(0.15, 1))
local bar = create("Frame", "Bar", health, {
	Position = UDim2.fromScale(0.19, 0.12),
	Size = UDim2.fromScale(0.8, 0.76),
	BackgroundColor3 = Color3.fromRGB(20, 22, 28),
	BorderSizePixel = 0,
})
create("UICorner", "Corner", bar, { CornerRadius = UDim.new(0.25, 0) })
create("UIStroke", "Outline", bar, { Thickness = 3, Color = INK })
local fill = create("Frame", "Fill", bar, {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0,
})
create("UICorner", "Corner", fill, { CornerRadius = UDim.new(0.25, 0) })
create("UIGradient", "Gradient", fill, {
	Color = ColorSequence.new(Color3.fromRGB(105, 255, 38), Color3.fromRGB(31, 200, 12)),
	Rotation = 90,
})
label("Value", bar, "98.92K/98.92K", UDim2.fromScale(0.04, 0.1), UDim2.fromScale(0.92, 0.8)).ZIndex = 3

hud.Parent = sg
task.wait() -- let AbsoluteSize update
squareStuds(hud)
if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return { hud = hud:GetFullName(), descendants = #hud:GetDescendants() }
