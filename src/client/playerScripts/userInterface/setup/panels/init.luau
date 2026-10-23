local Panels = {}

-- LifeCycle
-- Panels may be saved open in StarterGui while they're being edited; start every one closed.
function Panels:Init(player: Player)
	local PanelsGui = player.PlayerGui:WaitForChild("Panels")
	for _, panelFrame in pairs(PanelsGui:GetChildren()) do
		if not panelFrame:IsA("GuiObject") then
			continue
		end
		panelFrame.Visible = false
		panelFrame.Position = UDim2.fromScale(0.5, 1.5)
	end
end

return Panels
