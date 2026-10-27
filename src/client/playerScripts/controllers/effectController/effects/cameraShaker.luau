-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Utility
local RbxCameraShaker = require(ReplicatedStorage.src.utility.RbxCameraShaker)
local CameraShakeInstance = require(ReplicatedStorage.src.utility.RbxCameraShaker.CameraShakeInstance)

-->
local CameraShaker = {}

function CameraShaker._shakeCamera(shakeCFrame)
	workspace.CurrentCamera.CFrame = workspace.CurrentCamera.CFrame * shakeCFrame
end

-- props.ShakePreset: one of RbxCameraShaker's presets, or props.Shake: { Magnitude, Roughness, FadeIn, FadeOut }.
function CameraShaker:Play(_, props: { [string]: any })
	local custom = props.Shake
	if custom then
		local shake = CameraShakeInstance.new(custom.Magnitude, custom.Roughness, custom.FadeIn, custom.FadeOut)
		shake.PositionInfluence = Vector3.new(0.15, 0.15, 0.15)
		shake.RotationInfluence = Vector3.new(1, 1, 1)
		self.CamShake:Shake(shake)
		return
	end
	self.CamShake:Shake(RbxCameraShaker.Presets[props.ShakePreset])
end

function CameraShaker:Init()
	local renderPriority = Enum.RenderPriority.Camera.Value + 1
	self.CamShake = RbxCameraShaker.new(renderPriority, self._shakeCamera)
	self.CamShake:Start()
end

return CameraShaker
