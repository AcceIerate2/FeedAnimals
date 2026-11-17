local icons=require(game:GetService("ReplicatedStorage").src.GameConfiguration.General.mutationIconsConfig)
local Badge={}
function Badge.Set(parent, mutation)
	local badge=parent:FindFirstChild("MutationBadge")
	if not badge then
		badge=Instance.new("ImageLabel")
		badge.Name="MutationBadge"
		badge.BackgroundTransparency=1
		badge.AnchorPoint=Vector2.new(1,0)
		badge.Position=UDim2.fromScale(.98,.02)
		badge.Size=UDim2.fromScale(.31,.31)
		badge.ScaleType=Enum.ScaleType.Fit
		badge.ZIndex=5
		badge.Parent=parent
	end
	badge.Image=icons[mutation] or ""
	badge.Visible=badge.Image~=""
	badge:SetAttribute("Mutation",mutation or "Normal")
	return badge
end
return Badge
