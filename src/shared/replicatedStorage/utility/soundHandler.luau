-- Roblox Services
local SoundService = game:GetService("SoundService")

-- Utility
local TypeCheck = require(script.Parent.TypeCheck)

-->
local SoundHandler = {}

function SoundHandler:play(sound: Sound, config: { PlayOver: boolean, Parent: Instance? }?)
	assert(TypeCheck.Instance(sound), "sound arg must be an Instance")

	sound = config and config.PlayOver and sound:Clone() or sound
	sound.Parent = config and TypeCheck.Instance(config.Parent) and config.Parent or SoundService

	sound:Play()
	-- Sounds inside it are layers, played with it (Sfx.Upgrade.Tree is two sounds at once).
	for _, layer in sound:GetChildren() do
		if layer:IsA("Sound") then
			layer:Play()
		end
	end
	if config and config.PlayOver then
		sound.Ended:Once(function()
			-- Its layers may run longer.
			for _, layer in sound:GetChildren() do
				while layer:IsA("Sound") and layer.IsPlaying do
					layer.Ended:Wait()
				end
			end
			sound:Destroy()
		end)
	end
end

return SoundHandler
