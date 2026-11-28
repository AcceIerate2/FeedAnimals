-- Roblox Services
local SoundService = game:GetService("SoundService")

--
local MusicFolder = SoundService:WaitForChild("src"):WaitForChild("Music"):WaitForChild("Background")

-->
local MusicConfig = {}

-- In Order: the tracks that play (from SoundService.src.Music.Background), one after another, then round again.
-- Add, remove or reorder lines to pick the music.
MusicConfig.SoundTracks = {
	[1] = MusicFolder:WaitForChild("Music1"),
	[2] = MusicFolder:WaitForChild("Music2"),
}

MusicConfig.DefaultVolume = 0.35
MusicConfig.Enabled = true -- false: no background music, and no Music toggle in the top bar

return MusicConfig
