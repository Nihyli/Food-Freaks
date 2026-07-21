--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local LootMath = require(Shared:WaitForChild("LootMath"))
local EconomyBalance = require(Shared:WaitForChild("defs"):WaitForChild("EconomyBalance"))
local CombatBalance = require(Shared:WaitForChild("defs"):WaitForChild("CombatBalance"))

local RaidService = {}

local deps: { [string]: any } = nil :: any

type RaidState = {
	phase: string,
	targetPlotId: string,
	isBot: boolean,
	attackerPlayer: Player,
	defenderPlayer: Player?,
	encounterHandle: { id: string, isActive: () -> boolean }?,
	unbankedSnapshot: number,
	commandCooldowns: { [string]: number },
}

local activeRaids: { [number]: RaidState } = {}

local COMMAND_COOLDOWNS: { [string]: number } = {
	Focus = 15,
	Rally = 30,
	Retreat = 0,
}

local SHIELD_SECONDS = EconomyBalance.SHIELD_AFTER_RAID_SECONDS

local function getPlotModel(plotId: string): Model?
	if deps.WorldBuilder and deps.WorldBuilder.getPlotModel then
		return deps.WorldBuilder.getPlotModel(plotId)
	end
	return nil
end

local function teleportToPlot(player: Player, plotId: string)
	local model = getPlotModel(plotId)
	if not model then
		return
	end
	local viewPad = model:FindFirstChild("ViewPad")
	local target: BasePart? = nil
	if viewPad and viewPad:IsA("BasePart") then
		target = viewPad :: BasePart
	else
		local floor = model:FindFirstChild("Floor")
		if floor and floor:IsA("BasePart") then
			target = floor :: BasePart
		end
	end
	if not target then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		(root :: BasePart).CFrame = target.CFrame + Vector3.new(0, 3, 0)
	end
end

local function getPantryPart(plotId: string): (BasePart?, number)
	local model = getPlotModel(plotId)
	if not model then
		return nil, 0
	end
	local pantry = model:FindFirstChild("Pantry")
	if not pantry or not pantry:IsA("BasePart") then
		return nil, 0
	end
	local maxHp = pantry:GetAttribute("MaxHp")
	if typeof(maxHp) ~= "number" or maxHp <= 0 then
		maxHp = 600
	end
	return pantry :: BasePart, maxHp :: number
end

local function fireRaidState(raid: RaidState, extras: { [string]: any }?)
	local payload: { [string]: any } = {
		phase = raid.phase,
		targetPlotId = raid.targetPlotId,
		isBot = raid.isBot,
	}
	if extras then
		for k, v in extras do
			payload[k] = v
		end
	end
	deps.Network.fireClient(Constants.Remotes.RaidStateChanged, raid.attackerPlayer, payload)
	if raid.defenderPlayer then
		deps.Network.fireClient(Constants.Remotes.RaidStateChanged, raid.defenderPlayer, payload)
	end
end

local function resolveRaid(raid: RaidState, result: { winner: string, pantryDestroyed: boolean, defenderKills: number, retreated: boolean, durationUsed: number })
	raid.phase = "Resolved"

	local attackerPlayer = raid.attackerPlayer
	local attackerUserId = attackerPlayer.UserId
	local attackerProfile = deps.DataService.getProfile(attackerPlayer)
	local won = result.winner == "attacker"

	if raid.isBot then
		if attackerProfile then
			local cap = LootMath.stealCap(raid.unbankedSnapshot, attackerProfile.Base.ProductionLevel :: number)
			local loot = LootMath.botLootReward(cap)
			if loot > 0 then
				attackerProfile.Unbanked += loot
				deps.DataService.markDirty(attackerPlayer)
			end

			local trophyDelta = LootMath.botTrophyDelta(won)
			attackerProfile.Trophies = math.max(0, (attackerProfile.Trophies :: number) + trophyDelta)
			deps.DataService.markDirty(attackerPlayer)
			deps.DataService.syncLeaderstats(attackerPlayer)
		end
	else
		local defenderPlayer = raid.defenderPlayer
		local defenderProfile = if defenderPlayer then deps.DataService.getProfile(defenderPlayer) else nil

		if attackerProfile and defenderProfile and defenderPlayer then
			local cap = LootMath.stealCap(raid.unbankedSnapshot, attackerProfile.Base.ProductionLevel :: number)
			local loot = LootMath.partialLoot(cap, result.defenderKills, result.pantryDestroyed)
			local actualLoot = math.min(loot, defenderProfile.Unbanked :: number)

			if won and actualLoot > 0 then
				deps.EconomyService.transferSteal(defenderPlayer, attackerPlayer, actualLoot)
			end

			local attackerTrophies: number = attackerProfile.Trophies
			local defenderTrophies: number = defenderProfile.Trophies
			local atkDelta, defDelta = LootMath.trophyDelta(attackerTrophies, defenderTrophies, won)

			attackerProfile.Trophies = math.max(0, attackerTrophies + atkDelta)
			defenderProfile.Trophies = math.max(0, defenderTrophies + defDelta)
			deps.DataService.markDirty(attackerPlayer)
			deps.DataService.markDirty(defenderPlayer)
			deps.DataService.syncLeaderstats(attackerPlayer)
			deps.DataService.syncLeaderstats(defenderPlayer)

			if won then
				defenderProfile.ShieldUntil = os.time() + SHIELD_SECONDS

				table.insert(defenderProfile.RaidLog, {
					attackerName = attackerPlayer.DisplayName,
					won = false,
					loot = actualLoot,
					trophyDelta = defDelta,
					time = os.time(),
				})
				deps.DataService.markDirty(defenderPlayer)

				if defenderPlayer.Parent then
					deps.Network.fireClient(Constants.Remotes.DefenseReport, defenderPlayer, {
						attackerName = attackerPlayer.DisplayName,
						won = false,
						loot = actualLoot,
						trophyDelta = defDelta,
					})
				end
			elseif defenderPlayer.Parent then
				deps.Network.fireClient(Constants.Remotes.DefenseReport, defenderPlayer, {
					attackerName = attackerPlayer.DisplayName,
					won = true,
					loot = 0,
					trophyDelta = defDelta,
				})
			end
		end
	end

	if deps.MatchService then
		deps.MatchService.setLockout(attackerUserId, raid.targetPlotId)
	end

	deps.BaseService.setLocked(raid.targetPlotId, false)

	local attackerPlotId = deps.BaseService.getPlot(attackerPlayer)
	if attackerPlotId then
		teleportToPlot(attackerPlayer, attackerPlotId)
	end

	deps.Network.fireClient(Constants.Remotes.RaidResult, attackerPlayer, {
		won = won,
		isBot = raid.isBot,
		targetPlotId = raid.targetPlotId,
		pantryDestroyed = result.pantryDestroyed,
		defenderKills = result.defenderKills,
		retreated = result.retreated,
		durationUsed = result.durationUsed,
	})

	if won then
		if attackerProfile then
			attackerProfile.Stats.RaidsWon += 1
			deps.DataService.markDirty(attackerPlayer)
		end
		if deps.QuestService and deps.QuestService.addProgress then
			deps.QuestService.addProgress(attackerPlayer, "raid_win", 1)
		end
	else
		if attackerProfile then
			attackerProfile.Stats.RaidsLost += 1
			deps.DataService.markDirty(attackerPlayer)
		end
	end

	activeRaids[attackerUserId] = nil
end

local function handleStartRaid(player: Player, targetPlotId: any)
	if typeof(targetPlotId) ~= "string" then
		return
	end

	local attackerUserId = player.UserId

	if activeRaids[attackerUserId] then
		return
	end

	local attackerSquad = deps.CreatureService.getSquadSnapshot(player)
	if not attackerSquad or #attackerSquad < 1 then
		return
	end

	local attackerProfile = deps.DataService.getProfile(player)
	if not attackerProfile then
		return
	end

	local isBot = targetPlotId == "BotArena" or targetPlotId == deps.BotService.getBotPlotId()
	local defenderPlayer: Player? = nil
	local defenderSquad: { { build: any, stats: any, name: string } }
	local unbankedSnapshot: number
	local plotId: string

	if isBot then
		plotId = deps.BotService.getBotPlotId()
		local attackerPower = 0
		for _, c in attackerSquad do
			if c.stats then
				attackerPower += CombatBalance.getPowerScore(c.stats.hp or 0, c.stats.atk or 0, c.stats.spd or 0)
			end
		end
		defenderSquad = deps.BotService.makeBotSquad(attackerPower, "normal")
		unbankedSnapshot = 500
	else
		plotId = targetPlotId
		local attackerPlotId = deps.BaseService.getPlot(player)
		if plotId == attackerPlotId then
			return
		end

		defenderPlayer = deps.BaseService.getOwner(plotId)
		if not defenderPlayer then
			return
		end

		local defProfile = deps.DataService.getProfile(defenderPlayer)
		if not defProfile then
			return
		end

		if (defProfile.ShieldUntil :: number) >= os.time() then
			return
		end

		if deps.BaseService.isLocked(plotId) then
			return
		end

		if deps.MatchService and deps.MatchService.isLockedOut(attackerUserId, plotId) then
			return
		end

		defenderSquad = deps.CreatureService.getSquadSnapshot(defenderPlayer)
		if not defenderSquad or #defenderSquad < 1 then
			return
		end

		unbankedSnapshot = defProfile.Unbanked :: number
	end

	deps.BaseService.setLocked(plotId, true)

	attackerProfile.ShieldUntil = 0
	deps.DataService.markDirty(player)

	local raid: RaidState = {
		phase = "Deploying",
		targetPlotId = plotId,
		isBot = isBot,
		attackerPlayer = player,
		defenderPlayer = defenderPlayer,
		encounterHandle = nil,
		unbankedSnapshot = unbankedSnapshot,
		commandCooldowns = {},
	}
	activeRaids[attackerUserId] = raid

	fireRaidState(raid)

	teleportToPlot(player, plotId)

	local pantryPart, pantryMaxHp = getPantryPart(plotId)

	local handle = deps.CombatService.startEncounter({
		plotId = plotId,
		attackers = attackerSquad,
		defenders = defenderSquad,
		objective = { part = pantryPart, hp = pantryMaxHp },
		onEvent = function(events: { any })
			if not activeRaids[attackerUserId] then
				return
			end
			deps.Network.fireClient(Constants.Remotes.CombatEvents, player, events)
			if defenderPlayer and defenderPlayer.Parent then
				deps.Network.fireClient(Constants.Remotes.CombatEvents, defenderPlayer, events)
			end
		end,
		onFinished = function(result: { winner: string, pantryDestroyed: boolean, defenderKills: number, retreated: boolean, durationUsed: number })
			local currentRaid = activeRaids[attackerUserId]
			if not currentRaid then
				return
			end
			resolveRaid(currentRaid, result)
		end,
	})

	raid.encounterHandle = handle
	raid.phase = "Active"

	fireRaidState(raid, {
		endsAt = os.time() + CombatBalance.RAID_DURATION,
	})
end

local function handleSquadCommand(player: Player, commandId: any, targetId: any)
	if typeof(commandId) ~= "string" then
		return
	end
	if targetId ~= nil and typeof(targetId) ~= "string" then
		return
	end

	local raid = activeRaids[player.UserId]
	if not raid then
		return
	end
	if raid.attackerPlayer ~= player then
		return
	end
	if raid.phase ~= "Active" then
		return
	end

	if commandId ~= "Focus" and commandId ~= "Rally" and commandId ~= "Retreat" then
		return
	end

	local now = os.time()
	local cdExpiry = raid.commandCooldowns[commandId]
	if cdExpiry and now < cdExpiry then
		return
	end

	if not raid.encounterHandle then
		return
	end

	deps.CombatService.applyCommand(raid.encounterHandle, commandId, targetId)

	local cd = COMMAND_COOLDOWNS[commandId]
	if cd and cd > 0 then
		raid.commandCooldowns[commandId] = now + cd
	end

	if deps.QuestService and deps.QuestService.addProgress then
		deps.QuestService.addProgress(player, "commands", 1)
	end
end

local function onPlayerRemoving(player: Player)
	local raid = activeRaids[player.UserId]
	if not raid then
		return
	end

	if raid.encounterHandle and raid.encounterHandle.isActive() then
		deps.CombatService.applyCommand(raid.encounterHandle, "Retreat", nil)
	end
end

function RaidService.init(initDeps: { [string]: any })
	deps = initDeps

	deps.Network.register({
		name = Constants.Remotes.StartRaid,
		cooldown = 3,
		handler = function(player: Player, targetPlotId: any)
			handleStartRaid(player, targetPlotId)
		end,
	})

	deps.Network.register({
		name = Constants.Remotes.SquadCommand,
		rateLimit = { max = 10, window = 10 },
		handler = function(player: Player, commandId: any, targetId: any)
			handleSquadCommand(player, commandId, targetId)
		end,
	})

	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

function RaidService.start()
end

return RaidService
