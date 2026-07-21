--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local BodyPartDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("BodyPartDefinitions"))
local SynergyCore = require(Shared:WaitForChild("SynergyCore"))
local NameGenerator = require(Shared:WaitForChild("NameGenerator"))

local CreatureService = {}

local deps: { [string]: any } = nil :: any

local equippedIndex: { [number]: { [string]: { creatureIndex: number, slot: string } } } = {}

local CORE_SLOTS: { string } = { "Head", "Body", "Arms", "Legs" }
local VALID_SLOTS: { [string]: boolean } = {
	Head = true,
	Body = true,
	Arms = true,
	Legs = true,
	Topping = true,
}

local function isCreatureComplete(creature: { Slots: { [string]: string? } }): boolean
	for _, slot in CORE_SLOTS do
		if creature.Slots[slot] == nil then
			return false
		end
	end
	return true
end

local function getPlayerIndex(player: Player): { [string]: { creatureIndex: number, slot: string } }
	local userId = player.UserId
	if not equippedIndex[userId] then
		equippedIndex[userId] = {}
	end
	return equippedIndex[userId]
end

local function makeResolvePart(profile: { [string]: any }): (uuid: string) -> (any?, number?, string?)
	return function(uuid: string): (any?, number?, string?)
		local parts = profile.Parts :: { [string]: any }
		local inst = parts[uuid]
		if not inst then
			return nil, nil, nil
		end
		local partDef = (BodyPartDefinitions :: any)[inst.d :: string]
		return partDef, inst.r :: number, inst.t :: string?
	end
end

local function makeResolvePartDef(profile: { [string]: any }): (uuid: string) -> any?
	return function(uuid: string): any?
		local parts = profile.Parts :: { [string]: any }
		local inst = parts[uuid]
		if not inst then
			return nil
		end
		return (BodyPartDefinitions :: any)[inst.d :: string]
	end
end

local function rebuildEquippedIndex(player: Player)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	local idx: { [string]: { creatureIndex: number, slot: string } } = {}
	local creatures = profile.Creatures :: { any }
	for i, creature in creatures do
		local slots = creature.Slots :: { [string]: string? }
		for slotName, uuid in slots do
			if uuid ~= nil then
				idx[uuid] = { creatureIndex = i, slot = slotName }
			end
		end
	end
	equippedIndex[player.UserId] = idx
end

function CreatureService.recomputeCreature(player: Player, creatureIndex: number)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	local creatures = profile.Creatures :: { any }
	local creature = creatures[creatureIndex]
	if not creature then
		return
	end

	local stats = SynergyCore.computeStats(creature, makeResolvePart(profile))
	local name = NameGenerator.generate(creature, makeResolvePartDef(profile))

	creature.Stats = stats
	creature.Name = name
	deps.DataService.markDirty(player)
	deps.Network.fireClient(Constants.Remotes.CreatureChanged, player, creatureIndex, {
		Slots = creature.Slots,
		Stats = stats,
		Name = name,
	})
end

function CreatureService.init(initDeps: { [string]: any })
	deps = initDeps

	deps.Network.register({
		name = Constants.Remotes.EquipPart,
		rateLimit = { max = 10, window = 10 },
		handler = function(player: Player, uuid: any, creatureIndex: any)
			if typeof(uuid) ~= "string" or typeof(creatureIndex) ~= "number" then
				return
			end
			creatureIndex = math.floor(creatureIndex)
			if creatureIndex < 1 or creatureIndex > 3 then
				return
			end

			local profile = deps.DataService.getProfile(player)
			if not profile then
				return
			end

			local partInstance: any = nil
			if deps.InventoryService and deps.InventoryService.getPart then
				partInstance = deps.InventoryService.getPart(player, uuid)
			end
			if not partInstance then
				local parts = profile.Parts :: { [string]: any }
				partInstance = parts[uuid]
			end
			if not partInstance then
				return
			end

			local defId = partInstance.d :: string
			local partDef = (BodyPartDefinitions :: any)[defId]
			if not partDef then
				return
			end
			local slot: string = partDef.slot

			local creatures = profile.Creatures :: { any }
			local targetCreature = creatures[creatureIndex]
			if not targetCreature then
				return
			end

			local playerIdx = getPlayerIndex(player)

			local existing = playerIdx[uuid]
			if existing then
				local oldCreature = creatures[existing.creatureIndex]
				if oldCreature then
					oldCreature.Slots[existing.slot] = nil
				end
				playerIdx[uuid] = nil
				if existing.creatureIndex ~= creatureIndex then
					CreatureService.recomputeCreature(player, existing.creatureIndex)
				end
			end

			local oldUuid = targetCreature.Slots[slot] :: string?
			if oldUuid then
				playerIdx[oldUuid] = nil
			end

			targetCreature.Slots[slot] = uuid
			playerIdx[uuid] = { creatureIndex = creatureIndex, slot = slot }

			CreatureService.recomputeCreature(player, creatureIndex)

			if isCreatureComplete(targetCreature) then
				if deps.QuestService and deps.QuestService.addProgress then
					deps.QuestService.addProgress(player, "equip_full", 1)
				end
			end
		end,
	})

	deps.Network.register({
		name = Constants.Remotes.UnequipPart,
		rateLimit = { max = 10, window = 10 },
		handler = function(player: Player, creatureIndex: any, slotName: any)
			if typeof(creatureIndex) ~= "number" or typeof(slotName) ~= "string" then
				return
			end
			creatureIndex = math.floor(creatureIndex)
			if creatureIndex < 1 or creatureIndex > 3 then
				return
			end
			if not VALID_SLOTS[slotName] then
				return
			end

			local profile = deps.DataService.getProfile(player)
			if not profile then
				return
			end

			local creatures = profile.Creatures :: { any }
			local creature = creatures[creatureIndex]
			if not creature then
				return
			end

			local uuid = creature.Slots[slotName] :: string?
			if not uuid then
				return
			end

			creature.Slots[slotName] = nil

			local playerIdx = getPlayerIndex(player)
			playerIdx[uuid] = nil

			CreatureService.recomputeCreature(player, creatureIndex)
		end,
	})

	deps.Network.register({
		name = Constants.Remotes.SetSquadOrder,
		rateLimit = { max = 5, window = 10 },
		handler = function(player: Player, order: any)
			if typeof(order) ~= "table" then
				return
			end
			local arr = order :: { any }
			if #arr ~= 3 then
				return
			end

			local seen: { [number]: boolean } = {}
			for _, v in arr do
				if typeof(v) ~= "number" then
					return
				end
				local i = math.floor(v)
				if i < 1 or i > 3 or seen[i] then
					return
				end
				seen[i] = true
			end

			local profile = deps.DataService.getProfile(player)
			if not profile then
				return
			end

			profile.SquadOrder = { math.floor(arr[1]), math.floor(arr[2]), math.floor(arr[3]) }
			deps.DataService.markDirty(player)
		end,
	})

	deps.Network.register({
		name = Constants.Remotes.RenameCreature,
		rateLimit = { max = 5, window = 10 },
		handler = function(player: Player, creatureIndex: any)
			if typeof(creatureIndex) ~= "number" then
				return
			end
			creatureIndex = math.floor(creatureIndex)
			if creatureIndex < 1 or creatureIndex > 3 then
				return
			end

			local profile = deps.DataService.getProfile(player)
			if not profile then
				return
			end

			local creatures = profile.Creatures :: { any }
			local creature = creatures[creatureIndex]
			if not creature then
				return
			end

			local seed = math.floor(os.clock() * 100000 + math.random(1, 999999))
			local name = NameGenerator.generate(creature, makeResolvePartDef(profile), seed)
			creature.Name = name
			deps.DataService.markDirty(player)

			local stats = SynergyCore.computeStats(creature, makeResolvePart(profile))
			deps.Network.fireClient(Constants.Remotes.CreatureChanged, player, creatureIndex, {
				Slots = creature.Slots,
				Stats = stats,
				Name = name,
			})
		end,
	})
end

function CreatureService.getSquadSnapshot(player: Player): { { build: any, stats: any, name: string } }
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return {}
	end

	local creatures = profile.Creatures :: { any }
	local squadOrder = profile.SquadOrder :: { number }
	local resolvePart = makeResolvePart(profile)
	local result: { { build: any, stats: any, name: string } } = {}

	for _, idx in squadOrder do
		local creature = creatures[idx]
		if creature then
			local stats = SynergyCore.computeStats(creature, resolvePart)
			if stats.power > 0 then
				local resolvedSlots: { [string]: { defId: string, rarity: number }? } = {}
				local parts = profile.Parts :: { [string]: any }
				for slotName, uuid in creature.Slots :: { [string]: string? } do
					if uuid then
						local inst = parts[uuid]
						if inst then
							resolvedSlots[slotName] = {
								defId = inst.d :: string,
								rarity = inst.r :: number,
							}
						end
					end
				end

				table.insert(result, {
					build = { Slots = resolvedSlots },
					stats = stats,
					name = creature.Name or "Food Freak",
				})
			end
		end
	end

	return result
end

function CreatureService.start()
	local Players = game:GetService("Players")
	for _, player in Players:GetPlayers() do
		rebuildEquippedIndex(player)
	end
end

function CreatureService.onPlayerLoaded(player: Player)
	rebuildEquippedIndex(player)
	local profile = deps.DataService.getProfile(player)
	if profile then
		for i = 1, 3 do
			CreatureService.recomputeCreature(player, i)
		end
	end
end

function CreatureService.onPlayerRemoving(player: Player)
	equippedIndex[player.UserId] = nil
end

return CreatureService
