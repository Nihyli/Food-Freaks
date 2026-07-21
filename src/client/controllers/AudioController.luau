--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local AudioController = {}

local deps: { [string]: any } = {}
local sounds: { [string]: Sound } = {}
local sfxEnabled = true

-- Built-in engine sounds (always available, no uploads needed).
-- Swap for uploaded asset ids during the polish phase.
local SOUND_DEFS: { { name: string, id: string, volume: number, speed: number? } } = {
	{ name = "rollReveal", id = "rbxasset://sounds/swoosh.mp3", volume = 0.8 },
	{ name = "rollEpic", id = "rbxasset://sounds/electronicpingshort.wav", volume = 1.0, speed = 0.7 },
	{ name = "hit", id = "rbxasset://sounds/snap.mp3", volume = 0.5 },
	{ name = "crit", id = "rbxasset://sounds/splat.mp3", volume = 0.7 },
	{ name = "death", id = "rbxasset://sounds/uuhhh.mp3", volume = 0.6 },
	{ name = "raidWin", id = "rbxasset://sounds/electronicpingshort.wav", volume = 1.0, speed = 1.2 },
	{ name = "raidLose", id = "rbxasset://sounds/uuhhh.mp3", volume = 0.9, speed = 0.8 },
	{ name = "uiClick", id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.4, speed = 1.5 },
}

function AudioController.play(soundName: string)
	if not sfxEnabled then
		return
	end
	local sound = sounds[soundName]
	if sound then
		sound:Play()
	end
end

function AudioController.setSfxEnabled(enabled: boolean)
	sfxEnabled = enabled
end

function AudioController.init(initDeps: { [string]: any })
	deps = initDeps

	local folder = Instance.new("Folder")
	folder.Name = "GameSounds"
	folder.Parent = SoundService

	local preloadList: { Sound } = {}
	for _, def in SOUND_DEFS do
		local sound = Instance.new("Sound")
		sound.Name = def.name
		sound.SoundId = def.id
		sound.Volume = def.volume
		if def.speed then
			sound.PlaybackSpeed = def.speed
		end
		sound.Parent = folder
		sounds[def.name] = sound
		table.insert(preloadList, sound)
	end

	task.spawn(function()
		ContentProvider:PreloadAsync(preloadList)
	end)
end

function AudioController.start()
	deps.Net.onceProfileLoaded(function(profile: any)
		if profile and profile.Settings then
			if profile.Settings.Sfx == false then
				sfxEnabled = false
			end
		end
	end)
end

return AudioController
