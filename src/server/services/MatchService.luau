--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local MatchService = {}

local deps: { [string]: any } = nil :: any

local lockouts: { [string]: number } = {}

local LOCKOUT_DURATION = 10 * 60

local function cleanExpiredLockouts()
	local now = os.time()
	for key, expiresAt in lockouts do
		if now >= expiresAt then
			lockouts[key] = nil
		end
	end
end

function MatchService.setLockout(attackerUserId: number, plotId: string)
	local key = tostring(attackerUserId) .. ":" .. plotId
	lockouts[key] = os.time() + LOCKOUT_DURATION
end

function MatchService.isLockedOut(attackerUserId: number, plotId: string): boolean
	local key = tostring(attackerUserId) .. ":" .. plotId
	local expiresAt = lockouts[key]
	if not expiresAt then
		return false
	end
	if os.time() >= expiresAt then
		lockouts[key] = nil
		return false
	end
	return true
end

function MatchService.getTargets(player: Player): { { plotId: string, ownerName: string, trophies: number, unbankedEstimateTier: string, isBot: boolean } }
	cleanExpiredLockouts()

	local targets: { { plotId: string, ownerName: string, trophies: number, unbankedEstimateTier: string, isBot: boolean } } = {}
	local attackerPlotId = deps.BaseService.getPlot(player)
	local now = os.time()

	for _, otherPlayer in Players:GetPlayers() do
		if otherPlayer == player then
			continue
		end

		local plotId = deps.BaseService.getPlot(otherPlayer)
		if not plotId then
			continue
		end

		if plotId == attackerPlotId then
			continue
		end

		local profile = deps.DataService.getProfile(otherPlayer)
		if not profile then
			continue
		end

		if (profile.ShieldUntil :: number) >= now then
			continue
		end

		if deps.BaseService.isLocked(plotId) then
			continue
		end

		if MatchService.isLockedOut(player.UserId, plotId) then
			continue
		end

		local unbanked: number = profile.Unbanked
		local tier: string
		if unbanked < 100 then
			tier = "low"
		elseif unbanked <= 500 then
			tier = "med"
		else
			tier = "high"
		end

		table.insert(targets, {
			plotId = plotId,
			ownerName = otherPlayer.DisplayName,
			trophies = profile.Trophies :: number,
			unbankedEstimateTier = tier,
			isBot = false,
		})
	end

	table.insert(targets, {
		plotId = "BotArena",
		ownerName = "Bot Chef",
		trophies = 0,
		unbankedEstimateTier = "med",
		isBot = true,
	})

	return targets
end

function MatchService.init(initDeps: { [string]: any })
	deps = initDeps

	deps.Network.register({
		name = Constants.Remotes.RequestTargets,
		cooldown = 2,
		handler = function(player: Player)
			local targets = MatchService.getTargets(player)
			deps.Network.fireClient(Constants.Remotes.RaidTargets, player, targets)
		end,
	})
end

function MatchService.start()
end

return MatchService
