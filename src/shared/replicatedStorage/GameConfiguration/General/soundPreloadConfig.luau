-- Config
local animalEffectsConfig = require(script.Parent.animalEffectsConfig)
local eggsConfig = require(script.Parent.Parent.Gameplay.eggsConfig)
local zonesConfig = require(script.Parent.Parent.Gameplay.zonesConfig)

local SoundPreloadConfig = {}

--[[
	Sounds the client downloads as soon as it joins, so they play straight away the first time. A Sound that's
	played before its audio has loaded is silent (or late), which is what happens to sounds made on the spot
	from an id, like the egg crack.
	Folders: every Sound inside these (paths under SoundService) gets loaded.
	Ids: sounds made from an asset id in code. Add new ones here.
]]
SoundPreloadConfig.Folders = { "src/Sfx" }

SoundPreloadConfig.Ids = {
	eggsConfig.Hatch.CrackSound,
	eggsConfig.Reveal.Sound,
	eggsConfig.PlaceSound.Id,
	zonesConfig.Sounds.Ambient.Id,
	zonesConfig.Sounds.Attack.Id,
	zonesConfig.Sounds.Defeat.Id,
	animalEffectsConfig.PlotSound.Id,
}

return SoundPreloadConfig
