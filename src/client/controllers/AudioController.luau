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

local SOUND_DEFS: { { name: string, id: string, volume: number } } = {
	{ name = "rollReveal", id = "rbxassetid://0", volume = 0.8 },
	{ name = "rollEpic", id = "rbxassetid://0", volume = 1.0 },
	{ name = "hit", id = "rbxassetid://0", volume = 0.5 },
	{ name = "crit", id = "rbxassetid://0", volume = 0.7 },
	{ name = "death", id = "rbxassetid://0", volume = 0.6 },
	{ name = "raidWin", id = "rbxassetid://0", volume = 1.0 },
	{ name = "raidLose", id = "rbxassetid://0", volume = 0.9 },
	{ name = "uiClick", id = "rbxassetid://0", volume = 0.4 },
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
		if profile and profile.settings then
			if profile.settings.Sfx == false then
				sfxEnabled = false
			end
		end
	end)
end

return AudioController
