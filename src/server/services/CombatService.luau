--!strict
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatMath = require(Shared:WaitForChild("CombatMath"))
local CombatBalance = require(Shared:WaitForChild("defs"):WaitForChild("CombatBalance"))
local TraitDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("TraitDefinitions"))

local CombatService = {}

local deps: { [string]: any } = nil :: any

local TICK_RATE = 0.1
local ATTACK_RANGE = 6
local RETARGET_MOVE_THRESHOLD = 4
local RAID_DURATION: number = CombatBalance.RAID_DURATION

local FOCUS_COOLDOWN = 15
local RALLY_COOLDOWN = 30
local RALLY_MAGNITUDE = 0.30
local RALLY_DURATION = 8

local PANTRY_ID = "pantry"

local encounters: { [string]: any } = {}

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function getPosition(model: Model): Vector3?
	local part = model.PrimaryPart
	if part then
		return part.Position
	end
	return nil
end

local function isAlive(c: any): boolean
	return c.alive and c.model.Parent ~= nil
end

local function getEffectiveAtk(c: any): number
	local atk: number = c.stats.atk
	for _, s in c.statuses do
		if s.kind == "weaken" then
			atk *= (1 - s.magnitude)
		elseif s.kind == "rally" then
			atk *= (1 + s.magnitude)
		end
	end
	return atk
end

local function getEffectiveSpd(c: any): number
	local spd: number = c.stats.spd
	for _, s in c.statuses do
		if s.kind == "slow" then
			spd *= (1 - s.magnitude)
		elseif s.kind == "haste" then
			spd *= (1 + s.magnitude)
		elseif s.kind == "rally" then
			spd *= (1 + s.magnitude)
		end
	end
	return spd
end

local function getTargetPosition(enc: any, targetId: string): Vector3?
	if targetId == PANTRY_ID then
		return enc.objective.part.Position
	end
	local target = enc.combatants[targetId]
	if target and isAlive(target) then
		return getPosition(target.model)
	end
	return nil
end

local function hasLivingTeam(enc: any, team: string): boolean
	for _, c in enc.combatants do
		if c.team == team and isAlive(c) then
			return true
		end
	end
	return false
end

local function findNearestEnemy(enc: any, combatant: any): string?
	local pos = getPosition(combatant.model)
	if not pos then
		return nil
	end
	local enemyTeam = if combatant.team == "attack" then "defend" else "attack"
	local nearestId: string? = nil
	local nearestDist = math.huge
	for _, c in enc.combatants do
		if c.team == enemyTeam and isAlive(c) then
			local cPos = getPosition(c.model)
			if cPos then
				local dist = (pos - cPos).Magnitude
				if dist < nearestDist then
					nearestDist = dist
					nearestId = c.id
				end
			end
		end
	end
	return nearestId
end

-- ---------------------------------------------------------------------------
-- Status helpers
-- ---------------------------------------------------------------------------

local function applyStatus(combatant: any, kind: string, magnitude: number, duration: number, now: number, events: { any })
	if duration <= 0 then
		if kind == "heal" then
			local healAmt = magnitude * combatant.stats.maxHp
			combatant.stats.hp = math.min(combatant.stats.hp + healAmt, combatant.stats.maxHp)
		end
		return
	end
	combatant.statuses[kind] = {
		kind = kind,
		magnitude = magnitude,
		duration = duration,
		expiresAt = now + duration,
	}
	table.insert(events, { kind = "status", targetId = combatant.id, statusKind = kind, duration = duration })
end

local function processStatuses(combatant: any, now: number, events: { any })
	local expired: { string } = {}
	for statusKind, status in combatant.statuses do
		if now >= status.expiresAt then
			table.insert(expired, statusKind)
		elseif status.kind == "burn" then
			local burnDmg = status.magnitude * combatant.stats.maxHp * TICK_RATE
			combatant.stats.hp -= burnDmg
			table.insert(events, { kind = "damage", targetId = combatant.id, amount = burnDmg, crit = false })
			if combatant.stats.hp <= 0 then
				combatant.alive = false
				combatant.stats.hp = 0
				table.insert(events, { kind = "death", targetId = combatant.id })
			end
		end
	end
	for _, k in expired do
		combatant.statuses[k] = nil
	end
end

-- ---------------------------------------------------------------------------
-- Per-tick phases
-- ---------------------------------------------------------------------------

local function selectTarget(enc: any, combatant: any)
	-- Focus override for attackers
	if combatant.team == "attack" and enc.focusTarget then
		local ft: string = enc.focusTarget
		if ft == PANTRY_ID then
			if enc.objective.hp > 0 then
				combatant.target = PANTRY_ID
				return
			end
		else
			local fc = enc.combatants[ft]
			if fc and isAlive(fc) then
				combatant.target = ft
				return
			end
		end
		enc.focusTarget = nil
	end

	local nearest = findNearestEnemy(enc, combatant)
	if nearest then
		combatant.target = nearest
		return
	end

	if combatant.team == "attack" and enc.objective.hp > 0 then
		combatant.target = PANTRY_ID
	else
		combatant.target = nil
	end
end

local function moveToTarget(enc: any, combatant: any)
	if not combatant.target then
		return
	end
	local targetPos = getTargetPosition(enc, combatant.target)
	if not targetPos then
		return
	end
	if combatant.lastMoveTarget and (targetPos - combatant.lastMoveTarget).Magnitude < RETARGET_MOVE_THRESHOLD then
		return
	end
	combatant.humanoid:MoveTo(targetPos)
	combatant.lastMoveTarget = targetPos
end

local function processAttack(enc: any, combatant: any, now: number, events: { any })
	if not combatant.target or now < combatant.nextAttackAt then
		return
	end
	local pos = getPosition(combatant.model)
	if not pos then
		return
	end
	local targetPos = getTargetPosition(enc, combatant.target)
	if not targetPos then
		return
	end
	if (pos - targetPos).Magnitude > ATTACK_RANGE then
		return
	end

	local effectiveAtk = getEffectiveAtk(combatant)
	local effectiveSpd = getEffectiveSpd(combatant)
	local damage, isCrit = CombatMath.hitDamage(enc.rng, effectiveAtk)

	if combatant.target == PANTRY_ID then
		enc.objective.hp -= damage
		if enc.objective.hp < 0 then
			enc.objective.hp = 0
		end
		table.insert(events, {
			kind = "objective",
			objectiveId = PANTRY_ID,
			hp = enc.objective.hp,
			maxHp = enc.objective.maxHp,
		})
	else
		local target = enc.combatants[combatant.target]
		if target and isAlive(target) then
			if target.statuses["shieldSelf"] then
				target.statuses["shieldSelf"] = nil
				damage = 0
			end
			target.stats.hp -= damage
			table.insert(events, { kind = "damage", targetId = target.id, amount = damage, crit = isCrit })
			if target.stats.hp <= 0 then
				target.alive = false
				target.stats.hp = 0
				table.insert(events, { kind = "death", targetId = target.id })
				if target.team == "defend" then
					enc.defenderKills += 1
				end
			end
		end
	end

	-- Trait status application
	for _, traitId in combatant.stats.traits do
		local traitDef = (TraitDefinitions :: any)[traitId]
		if traitDef and CombatMath.rollStatus(enc.rng, traitDef) then
			local si = traitDef.status
			local selfTargeted = (si.kind == "heal" or si.kind == "haste" or si.kind == "shieldSelf")
			if selfTargeted then
				applyStatus(combatant, si.kind, si.magnitude, si.duration, now, events)
			elseif combatant.target ~= PANTRY_ID then
				local target = enc.combatants[combatant.target]
				if target and isAlive(target) then
					applyStatus(target, si.kind, si.magnitude, si.duration, now, events)
				end
			end
		end
	end

	combatant.nextAttackAt = now + CombatMath.attackPeriod(effectiveSpd)
end

-- ---------------------------------------------------------------------------
-- Finish / cleanup
-- ---------------------------------------------------------------------------

local function finishEncounter(enc: any, winner: string, pantryDestroyed: boolean, retreated: boolean)
	if not enc.active then
		return
	end
	enc.active = false

	local result = {
		winner = winner,
		pantryDestroyed = pantryDestroyed,
		defenderKills = enc.defenderKills,
		retreated = retreated,
		durationUsed = tick() - enc.startTime,
	}

	for _, c in enc.combatants do
		if c.model and c.model.Parent then
			deps.CreatureFactory.despawn(c.model)
		end
	end

	encounters[enc.id] = nil
	enc.onFinished(result)
end

local function checkFinishConditions(enc: any, now: number): boolean
	if now - enc.startTime >= RAID_DURATION then
		finishEncounter(enc, "defend", false, false)
		return true
	end
	if not hasLivingTeam(enc, "attack") then
		finishEncounter(enc, "defend", false, false)
		return true
	end
	local defendersAlive = hasLivingTeam(enc, "defend")
	if not defendersAlive and enc.objective.hp <= 0 then
		finishEncounter(enc, "attack", true, false)
		return true
	end
	return false
end

-- ---------------------------------------------------------------------------
-- Simulation loop
-- ---------------------------------------------------------------------------

local function runSimulation(enc: any)
	while enc.active do
		task.wait(TICK_RATE)
		if not enc.active then
			break
		end

		local now = tick()
		local events: { any } = {}

		for _, c in enc.combatants do
			if isAlive(c) then
				processStatuses(c, now, events)
			end
		end

		for _, c in enc.combatants do
			if isAlive(c) then
				selectTarget(enc, c)
			end
		end

		for _, c in enc.combatants do
			if isAlive(c) then
				moveToTarget(enc, c)
			end
		end

		for _, c in enc.combatants do
			if isAlive(c) then
				processAttack(enc, c, now, events)
			end
		end

		if checkFinishConditions(enc, now) then
			if #events > 0 then
				enc.onEvent(events)
			end
			break
		end

		if #events > 0 then
			enc.onEvent(events)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------------

local function spawnSide(
	snapshots: { any },
	spawnPads: { Instance },
	team: string,
	combatants: { [string]: any }
)
	for i, snapshot in snapshots do
		local padIndex = ((i - 1) % #spawnPads) + 1
		local pad = spawnPads[padIndex] :: BasePart
		local cframe = pad.CFrame + Vector3.new(0, 3, 0)
		local model = deps.CreatureFactory.spawnCreature(snapshot, cframe, team)
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		local id: string = model:GetAttribute("CombatantId")

		local stats = snapshot.stats :: any
		local traits: { string } = if stats.abilities then stats.abilities else {}

		combatants[id] = {
			id = id,
			model = model,
			humanoid = humanoid,
			stats = {
				hp = stats.hp :: number,
				maxHp = stats.hp :: number,
				atk = stats.atk :: number,
				spd = stats.spd :: number,
				traits = traits,
			},
			team = team,
			target = nil :: string?,
			nextAttackAt = tick(),
			statuses = {} :: { [string]: any },
			lastMoveTarget = nil :: Vector3?,
			alive = true,
		}
	end
end

function CombatService.startEncounter(config: any): any
	local encounterId = HttpService:GenerateGUID(false)
	local plotId: string = config.plotId

	local foodCourt = workspace:FindFirstChild("FoodCourt") :: Instance
	local plot = foodCourt:FindFirstChild(plotId) :: Instance
	local attackerPads = (plot:FindFirstChild("AttackerSpawns") :: Instance):GetChildren()
	local defenderPads = (plot:FindFirstChild("DefenderSpawns") :: Instance):GetChildren()

	local combatants: { [string]: any } = {}
	spawnSide(config.attackers, attackerPads, "attack", combatants)
	spawnSide(config.defenders, defenderPads, "defend", combatants)

	local enc: any = {
		id = encounterId,
		plotId = plotId,
		combatants = combatants,
		objective = {
			part = config.objective.part :: BasePart,
			hp = config.objective.hp :: number,
			maxHp = config.objective.hp :: number,
		},
		onEvent = config.onEvent,
		onFinished = config.onFinished,
		active = true,
		startTime = tick(),
		commandCooldowns = {} :: { [string]: number },
		focusTarget = nil :: string?,
		rng = Random.new(),
		defenderKills = 0,
	}

	encounters[encounterId] = enc
	task.spawn(runSimulation, enc)

	return {
		id = encounterId,
		isActive = function(): boolean
			return enc.active
		end,
	}
end

function CombatService.applyCommand(handle: any, commandId: string, targetId: string?)
	local enc = encounters[handle.id]
	if not enc or not enc.active then
		return
	end

	if commandId == "Retreat" then
		finishEncounter(enc, "defend", false, true)
		return
	end

	local now = tick()

	if commandId == "Focus" then
		local readyAt: number = enc.commandCooldowns["Focus"] or 0
		if now < readyAt then
			return
		end
		enc.commandCooldowns["Focus"] = now + FOCUS_COOLDOWN

		if targetId then
			if targetId == PANTRY_ID or (enc.combatants[targetId] and isAlive(enc.combatants[targetId])) then
				enc.focusTarget = targetId
				for _, c in enc.combatants do
					if c.team == "attack" and isAlive(c) then
						c.target = targetId
						c.lastMoveTarget = nil
					end
				end
			end
		end
	elseif commandId == "Rally" then
		local readyAt: number = enc.commandCooldowns["Rally"] or 0
		if now < readyAt then
			return
		end
		enc.commandCooldowns["Rally"] = now + RALLY_COOLDOWN

		local events: { any } = {}
		for _, c in enc.combatants do
			if c.team == "attack" and isAlive(c) then
				applyStatus(c, "rally", RALLY_MAGNITUDE, RALLY_DURATION, now, events)
			end
		end
		if #events > 0 then
			enc.onEvent(events)
		end
	end
end

function CombatService.init(initDeps: { [string]: any })
	deps = initDeps
end

function CombatService.start() end

return CombatService
