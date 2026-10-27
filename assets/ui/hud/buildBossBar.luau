-- One-time Studio asset builder for the boss health bar at the top of the HUD (Hud.BossBar).
-- Layout from the reference (boss name over a wide bar, top centre); design from the HUD itself: the name
-- is styled like Hud.Cash and the bar is Hud.Stats.Health.Bar. BossController shows it within a boss's
-- FaceRadius and fills it from the boss's Health.
-- Roblox Services
local sg = game:GetService("StarterGui")
local history = game:GetService("ChangeHistoryService")

local recording = history:TryBeginRecording("CreateBossBar", "Create boss health bar")

-->
local hud = sg.Hud
local old = hud:FindFirstChild("BossBar")
if old then
	old:Destroy()
end

local frame = Instance.new("Frame")
frame.Name = "BossBar"
frame.AnchorPoint = Vector2.new(0.5, 0)
frame.Position = UDim2.fromScale(0.5, 0.125) -- just under the cash
frame.Size = UDim2.fromScale(0.46, 0.105)
frame.BackgroundTransparency = 1
frame.Visible = false

local title = hud.Cash:Clone()
title.Name = "BossName"
title.Text = "Scythe Bee"
title.TextColor3 = Color3.new(1, 1, 1)
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.fromScale(0.5, 0)
title.Size = UDim2.fromScale(1, 0.48)
title.Parent = frame

local bar = hud.Stats.Health.Bar:Clone()
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.fromScale(0.5, 1)
bar.Size = UDim2.fromScale(1, 0.48)
bar.Value.Text = "1K/1K"
bar.Parent = frame

-- Damage per sting under the bar: the sword icon and a red number.
local damage = Instance.new("Frame")
damage.Name = "Damage"
damage.AnchorPoint = Vector2.new(0.5, 0)
damage.Position = UDim2.fromScale(0.5, 1.08)
damage.Size = UDim2.fromScale(0.3, 0.55)
damage.BackgroundTransparency = 1
local icon = Instance.new("ImageLabel")
icon.Name = "Icon"
icon.BackgroundTransparency = 1
icon.Image = "rbxassetid://101585840843592"
icon.ScaleType = Enum.ScaleType.Fit
icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
icon.AnchorPoint = Vector2.new(1, 0.5)
icon.Position = UDim2.fromScale(0.47, 0.5)
icon.Size = UDim2.fromScale(1.15, 1.15)
icon.Parent = damage
local value = hud.Cash:Clone()
value.Name = "Value"
value.Text = "5"
value.TextColor3 = Color3.fromRGB(255, 63, 69)
value.TextXAlignment = Enum.TextXAlignment.Left
value.AnchorPoint = Vector2.new(0, 0.5)
value.Position = UDim2.fromScale(0.53, 0.5)
value.Size = UDim2.fromScale(0.47, 1)
value.Parent = damage
damage.Parent = frame

frame.Parent = hud
if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return frame:GetFullName()
