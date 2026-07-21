--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local Network = {}

local remotes: { [string]: RemoteEvent } = {}

local rateLimits: { [Player]: { [string]: { number } } } = {}
local lastFire: { [Player]: { [string]: number } } = {}
local violations: { [Player]: number } = {}

local isStudio: boolean = RunService:IsStudio()

function Network.init(_deps: { [string]: any })
	local remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage

	for _, remoteName in Constants.Remotes do
		local remote = Instance.new("RemoteEvent")
		remote.Name = remoteName
		remote.Parent = remotesFolder
		remotes[remoteName] = remote
	end
end

function Network.register(config: {
	name: string,
	handler: (player: Player, ...any) -> (),
	validator: ((player: Player, ...any) -> (boolean, string?))?,
	cooldown: number?,
	rateLimit: { window: number?, max: number? }?,
})
	local remote = remotes[config.name]
	if not remote then
		error(`[Network] Cannot register unknown remote: {config.name}`)
	end

	local window: number = Constants.RATE_LIMIT_WINDOW
	local max: number = Constants.RATE_LIMIT_MAX
	if config.rateLimit then
		if config.rateLimit.window then
			window = config.rateLimit.window
		end
		if config.rateLimit.max then
			max = config.rateLimit.max
		end
	end

	local cooldown: number? = config.cooldown

	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		local now = tick()

		-- 1. Sliding-window rate limit
		if not rateLimits[player] then
			rateLimits[player] = {}
		end
		if not rateLimits[player][config.name] then
			rateLimits[player][config.name] = {}
		end

		local timestamps = rateLimits[player][config.name]
		local cutoff = now - window
		local filtered: { number } = {}
		for _, t in timestamps do
			if t > cutoff then
				table.insert(filtered, t)
			end
		end
		rateLimits[player][config.name] = filtered

		if #filtered >= max then
			violations[player] = (violations[player] or 0) + 1
			warn(`[Network] Rate limit: {player.Name} on {config.name} (violation {violations[player]})`)
			if isStudio then
				print(`[Network][Debug] Dropped request from {player.Name} on {config.name} — {#filtered}/{max} in window`)
			end
			if violations[player] >= Constants.RATE_LIMIT_KICK_AFTER then
				player:Kick("Too many requests.")
			end
			return
		end

		table.insert(filtered, now)
		rateLimits[player][config.name] = filtered

		-- 2. Per-remote cooldown
		if cooldown then
			if not lastFire[player] then
				lastFire[player] = {}
			end
			local last = lastFire[player][config.name]
			if last and (now - last) < cooldown then
				violations[player] = (violations[player] or 0) + 1
				warn(`[Network] Cooldown: {player.Name} on {config.name} (violation {violations[player]})`)
				if isStudio then
					print(`[Network][Debug] Cooldown drop for {player.Name} on {config.name} — {string.format("%.2f", now - last)}s < {cooldown}s`)
				end
				if violations[player] >= Constants.RATE_LIMIT_KICK_AFTER then
					player:Kick("Too many requests.")
				end
				return
			end
			lastFire[player][config.name] = now
		end

		-- 3. Validator (silent drop on failure)
		if config.validator then
			local ok, _reason = config.validator(player, ...)
			if not ok then
				return
			end
		end

		-- 4. Handler
		config.handler(player, ...)
	end)
end

function Network.fireClient(name: string, player: Player, ...: any)
	local remote = remotes[name]
	if not remote then
		error(`[Network] Unknown remote: {name}`)
	end
	remote:FireClient(player, ...)
end

function Network.fireAllClients(name: string, ...: any)
	local remote = remotes[name]
	if not remote then
		error(`[Network] Unknown remote: {name}`)
	end
	remote:FireAllClients(...)
end

function Network.cleanupPlayer(player: Player)
	rateLimits[player] = nil
	lastFire[player] = nil
	violations[player] = nil
end

function Network.start()
end

return Network
