-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)
local topbarplus = require(ReplicatedStorage.src.Packages.topbarplus)

-- Config
local musicConfig = require(ReplicatedStorage.src.GameConfiguration.General.musicConfig)

-- Helpers
local createTween = TweenService.Create

-->
local MusicController = knit.CreateController({
	Name = "MusicController",
	Config = musicConfig,
	Volume = 1, -- the Music toggle (1 on, 0 off)
	EventTrack = nil, -- the event's music playing instead of the background tracks (SetEventMusic)
	Paused = {}, -- background tracks paused for it, to pick up where they were
})

-- Public Methods
function MusicController:AdjustVolume(number)
	self.Volume = number
	if self.EventTrack then
		createTween(TweenService, self.EventTrack, TweenInfo.new(0.5), { Volume = self.Config.DefaultVolume * number }):Play()
	end
	for _, sound: Sound in pairs(self.Config.SoundTracks) do
		local newVolume = self.Config.DefaultVolume * number -- 0.5x, 1x, 0x
		createTween(TweenService, sound, TweenInfo.new(0.5), {
			Volume = newVolume,
		}):Play()
	end
end

-- An event's music (EventController): it loops instead of the background tracks, which pick back up where they
-- stopped once it's nil again.
function MusicController:SetEventMusic(track: Sound?)
	if track == self.EventTrack or not self.Config.Enabled then
		return
	end
	if self.EventTrack then
		self.EventTrack:Stop()
	end
	self.EventTrack = track
	if track then
		for _, sound: Sound in self.Config.SoundTracks do
			if sound.IsPlaying then
				sound:Pause()
				table.insert(self.Paused, sound)
			end
		end
		track.Looped = true
		track.Volume = self.Config.DefaultVolume * self.Volume
		track.TimePosition = 0
		track:Play()
	else
		for _, sound in self.Paused do
			sound:Resume()
		end
		table.clear(self.Paused)
	end
end

-- Private Methods
function MusicController:destroyBackpackButton()
	if not MusicController.topBarBackpackBtn then
		return
	end
	MusicController.topBarBackpackBtn:destroy()
	MusicController.topBarBackpackBtn = nil
end

-- LifeCycle
function MusicController:KnitInit()
	self:destroyBackpackButton()
	if not self.Config.Enabled then
		return
	end

	self.topBarBackpackBtn = topbarplus
		.new()
		:setName("Music")
		:setImage("rbxassetid://121511542895380", "Deselected")
		:setImage("rbxassetid://117072134589179", "Selected")
		:setImageScale(0.5)
		:setCaption("Toggle Music")
		:bindToggleKey(Enum.KeyCode.M)
		:autoDeselect(false)
		:setOrder(0)

	self.topBarBackpackBtn:select()
	self.topBarBackpackBtn.toggled:Connect(function(isToggled)
		self:AdjustVolume(isToggled and 1 or 0)
	end)

	task.spawn(function()
		while task.wait() do
			for _, sound: Sound in ipairs(self.Config.SoundTracks) do
				while self.EventTrack do -- (the next track waits for the event to end)
					task.wait(0.5)
				end
				sound:Play()
				sound.Ended:Wait()
				task.wait()
			end
		end
	end)
end

return MusicController
