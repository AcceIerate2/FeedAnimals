-- One-time Studio asset builder for the base upgrade sign (StarterGui.PlotSignTemplate).
-- Text and buttons straight on the wood, from EscapeRisingLavaForAnimals' PlotSignTemplate, copied into
-- ServerStorage.PlotSignReference first (SerializationService -> DeserializeInstancesAsync).
-- Sized for PlotUpgradeSign.UI's 4.5 x 4 stud face; a PlotController clones it per plot and sets Adornee.
-- Roblox Services
local sg = game:GetService("StarterGui")
local ServerStorage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService")

-- Config
local I = {
	Bee = "rbxassetid://106402586612397",
	Cash = "rbxassetid://123906503865084",
}
local PPS = 200 -- Canvas is 900 x 800 on the 4.5 x 4 stud face.
local BUTTON = { Width = 760, Height = 190 } -- Offsets, like Escape's sign buttons.

local reference = ServerStorage:FindFirstChild("PlotSignReference")
assert(reference, "Copy Escape's PlotSignTemplate into ServerStorage.PlotSignReference first")
local recording = history:TryBeginRecording("CreatePlotSign", "Create plot upgrade sign")

-->
local old = sg:FindFirstChild("PlotSignTemplate")
if old then
	old:Destroy()
end

local gui = reference:Clone()
gui.Name = "PlotSignTemplate"
gui.Face = Enum.NormalId.Right
gui.PixelsPerStud = PPS
gui.LightInfluence = 0
gui.Background:Destroy()
gui.Level:Destroy()

-- Lvl 1 ▶ Lvl 2
local title = gui.Title
title.Text = "Lvl 1 ▶ Lvl 2"
title.Position = UDim2.new(0.5, 0, 0, 20)
title.Size = UDim2.fromOffset(820, 150)
title.UIStroke.Thickness = 8
-- TextScaled stops at 100px; a fixed size lets the PlotController's UIScale enlarge it on others' signs.
title.TextScaled = false
title.TextSize = 100

-- Bee slots: icon and "8/10", centred together.
local slots = Instance.new("Frame")
slots.Name = "Slots"
slots.AnchorPoint = Vector2.new(0.5, 0)
slots.Position = UDim2.new(0.5, 0, 0, 180)
slots.Size = UDim2.fromOffset(820, 100)
slots.BackgroundTransparency = 1
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 16)
list.Parent = slots
local icon = Instance.new("ImageLabel")
icon.Name = "Icon"
icon.BackgroundTransparency = 1
icon.Image = I.Bee
icon.ScaleType = Enum.ScaleType.Fit
icon.Size = UDim2.fromOffset(100, 100)
icon.Parent = slots
local label = gui.Slots
label.Name = "Label"
label.LayoutOrder = 1
label.AnchorPoint = Vector2.zero
label.TextScaled = false
label.TextSize = 80
label.AutomaticSize = Enum.AutomaticSize.X
label.Size = UDim2.fromOffset(0, 100)
label.TextColor3 = Color3.new(1, 1, 1)
label.Text = "8/10"
label.UIStroke.Thickness = 6
label.Parent = slots
slots.Parent = gui

-- Cash and Robux buttons, stacked.
local upgrade = gui.Upgrade
upgrade.Position = UDim2.new(0.5, 0, 0, 295)
upgrade.Size = UDim2.fromOffset(BUTTON.Width, BUTTON.Height)
upgrade.Icon.Image = I.Cash
upgrade.Label.Text = "$10K"

local robux = gui.Robux
robux.Position = UDim2.new(0.5, 0, 0, 510)
robux.Size = UDim2.fromOffset(BUTTON.Width, BUTTON.Height)
robux.Label.Text = `{utf8.char(0xE002)} 49`
robux.Visible = true

-- Replaces the cash button at the last level.
local maxLevel = gui.MaxLevel
maxLevel.Position = UDim2.new(0.5, 0, 0, 335)
maxLevel.Size = UDim2.fromOffset(BUTTON.Width, 110)
maxLevel.UIStroke.Thickness = 6
maxLevel.Visible = false

-- Adorned only while the stud tiles are measured.
gui.Adornee = workspace.Plots:FindFirstChild("Plot").PlotUpgradeSign.UI
gui.Parent = sg
task.wait() -- let AbsoluteSize update
for _, studs in gui:GetDescendants() do
	if studs:IsA("ImageLabel") and studs.Name == "Studs" and studs.ScaleType == Enum.ScaleType.Tile then
		local size = studs.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			studs.TileSize = UDim2.fromScale(108 / size.X, 108 / size.Y)
		end
	end
end
gui.Adornee = nil

if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return { gui = gui:GetFullName(), descendants = #gui:GetDescendants() }
