-- Roblox Services
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local utility = require(ReplicatedStorage.src.UIUtility.utility)
local InstanceCreator = require(ReplicatedStorage.src.utility.InstanceCreator)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Essentials
local blur = InstanceCreator("BlurEffect", "Blur", Lighting, {
	Enabled = true,
	Size = 0,
}) :: BlurEffect

-- Helper functions
local createTween = TweenService.Create

-->
local feel = require(ReplicatedStorage.src.GameConfiguration.General.uiFeelConfig).Panels
local CurrentVisiblePanel = nil
local _TweenInfo = TweenInfo.new(feel.Time)

local activeTweens: { [GuiObject]: Tween } = {}

local config = {
	[true] = UDim2.fromScale(0.5, 1.25),
	[false] = UDim2.fromScale(0.5, 0.5),
}

local sfx = {
	[true] = SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("UI"):WaitForChild("PanelClose"),
	[false] = SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("UI"):WaitForChild("Panel"),
}

-- A panel's own opening sound (uiFeelConfig.Panels.OpenSounds), made once each.
local ownSounds: { [string]: Sound } = {}
local function ownOpenSound(panelName: string?): Sound?
	local settings = panelName and feel.OpenSounds and feel.OpenSounds[panelName]
	if not settings or typeof(settings.Id) ~= "string" or settings.Id == "" then
		return nil
	end
	local sound = ownSounds[panelName :: string]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = `{panelName}Open`
		sound.SoundId = settings.Id
		sound.Volume = settings.Volume or 0.5
		sound.Parent = SoundService
		ownSounds[panelName :: string] = sound
	end
	return sound
end

local function playSfx(isCurrentlyVisible: boolean, panelName: string?)
	-- Opening a panel with a sound of its own plays that instead.
	local sfxToPlay: Sound? = (not isCurrentlyVisible and ownOpenSound(panelName)) or sfx[isCurrentlyVisible]
	if not sfxToPlay or not feel.Sound then
		return
	end
	soundHandler:play(sfxToPlay, {
		Parent = SoundService,
		PlayOver = true,
	})
end

local function toggleFov(isCurrentlyVisible)
	if not feel.ZoomCamera then
		return
	end
	local CameraController = knit.GetController("CameraController")
	if isCurrentlyVisible then
		CameraController:UpdateFov(70, _TweenInfo)
	else
		CameraController:UpdateFov(40, _TweenInfo)
	end
end

local function toggleBlur(isCurrentlyVisible)
	local blurSize = isCurrentlyVisible and 0 or feel.Blur
	if feel.Time <= 0 then
		blur.Size = blurSize
		return
	end
	createTween(TweenService, blur, _TweenInfo, {
		Size = blurSize,
	}):Play()
end

-- silent: another panel's opening in its place, so only that one's heard.
local function animate(panel: GuiObject, isClosing: boolean, silent: boolean?)
	panel.Visible = true

	if not isClosing and panel.Name == "Parts" and feel.Sound then
		soundHandler:play(
			SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("UI"):WaitForChild("ShopEntrance"),
			{
				Parent = SoundService,
				PlayOver = true,
			}
		)
	end

	toggleFov(isClosing)
	toggleBlur(isClosing)

	if activeTweens[panel] then
		activeTweens[panel]:Cancel()
		activeTweens[panel] = nil
	end

	if feel.Time <= 0 then
		panel.Position = config[false]
		panel.Visible = not isClosing
		if not silent then
			playSfx(isClosing, panel.Name)
		end
		return
	end

	local tween = createTween(TweenService, panel, _TweenInfo, {
		Position = config[isClosing],
	})
	activeTweens[panel] = tween

	tween:Play()
	tween.Completed:Once(function(playbackState: Enum.PlaybackState)
		tween:Destroy()
		-- Cancelled (it was reopened or closed again mid-slide) or replaced: the newer slide owns the panel now.
		-- (Completed fires on Cancel too, and later, so without this a quick out-and-back-in hid the open panel.)
		if playbackState ~= Enum.PlaybackState.Completed or activeTweens[panel] ~= tween then
			return
		end
		activeTweens[panel] = nil

		if isClosing then
			panel.Visible = false
		end
	end)

	if not silent then
		playSfx(isClosing, panel.Name)
	end
end

local PanelToggler = {}

function PanelToggler.Toggle(button)
	local panelName = TypeCheck.Instance(button) and button:GetAttribute("PanelName") or button
	if not TypeCheck.string(panelName) then
		return
	end

	local panel = utility.getPanel(panelName)
	if not TypeCheck.Instance(panel) then
		return
	end

	local previous = CurrentVisiblePanel
	local isClosing = (previous == panel)

	CurrentVisiblePanel = if isClosing then nil else panel

	if previous and previous ~= panel then
		animate(previous, true, true)
	end

	animate(panel, isClosing)

	local panelController = knit.GetController("PanelController")
	panelController:UpdateActivePanel((function()
		if isClosing and panelController.ActivePanel == panelName then
			return nil
		end
		return not isClosing and panelName or nil
	end)())

	panelController.PanelStateChanged:Fire({
		PanelName = panelName,
		Visible = not isClosing,
	})
end

function PanelToggler.GetCurrentVisiblePanel()
	return CurrentVisiblePanel
end

return PanelToggler
