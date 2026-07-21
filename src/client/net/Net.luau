--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local Net = {}

local REMOTE_TIMEOUT = 10

local remotesFolder: Folder? = nil
local remoteCache: { [string]: RemoteEvent } = {}

local profileData: any = nil
local profileLoaded: boolean = false
local profileLoadedCallbacks: { (any) -> () } = {}
local profileListenerSetup: boolean = false

local function getRemotesFolder(): Folder?
	if remotesFolder then
		return remotesFolder
	end
	local folder = ReplicatedStorage:WaitForChild("Remotes", REMOTE_TIMEOUT)
	if folder then
		remotesFolder = folder :: Folder
		return remotesFolder
	end
	warn("[Net] Remotes folder not found after timeout")
	return nil
end

local function getRemote(name: string): RemoteEvent?
	local cached = remoteCache[name]
	if cached then
		return cached
	end
	local folder = getRemotesFolder()
	if not folder then
		return nil
	end
	local remote = folder:WaitForChild(name, REMOTE_TIMEOUT)
	if remote then
		remoteCache[name] = remote :: RemoteEvent
		return remote :: RemoteEvent
	end
	warn(`[Net] Remote '{name}' not found after timeout`)
	return nil
end

local function ensureProfileListener()
	if profileListenerSetup then
		return
	end
	profileListenerSetup = true

	local remote = getRemote(Constants.Remotes.ProfileLoaded)
	if not remote then
		warn("[Net] Could not find ProfileLoaded remote")
		return
	end

	remote.OnClientEvent:Connect(function(data: any)
		profileData = data
		profileLoaded = true
		for _, callback in profileLoadedCallbacks do
			task.spawn(callback, data)
		end
		table.clear(profileLoadedCallbacks)
	end)
end

function Net.init(_deps: { [string]: any })
	ensureProfileListener()
end

function Net.start()
end

function Net.on(name: string, callback: (...any) -> ()): { Disconnect: () -> () }
	local remote = getRemote(name)
	if not remote then
		warn(`[Net] Cannot listen: remote '{name}' not found`)
		return { Disconnect = function() end }
	end

	local connection = remote.OnClientEvent:Connect(callback)
	return {
		Disconnect = function()
			connection:Disconnect()
		end,
	}
end

function Net.fire(name: string, ...: any)
	local remote = getRemote(name)
	if not remote then
		warn(`[Net] Cannot fire: remote '{name}' not found`)
		return
	end
	remote:FireServer(...)
end

function Net.onceProfileLoaded(callback: (any) -> ())
	ensureProfileListener()
	if profileLoaded then
		task.spawn(callback, profileData)
	else
		table.insert(profileLoadedCallbacks, callback)
	end
end

function Net.getProfile(): any?
	return profileData
end

return Net
