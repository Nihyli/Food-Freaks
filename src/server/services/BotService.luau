--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatBalance = require(Shared:WaitForChild("defs"):WaitForChild("CombatBalance"))
local BodyPartDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("BodyPartDefinitions"))
local NameGenerator = require(Shared:WaitForChild("NameGenerator"))

local BotService = {}

local BOT_PLOT_ID = "BotArena"

-- Pre-build per-slot part lists for fast random picks.
local partsBySlot: { [string]: { any } } = {}
do
	for _, def in BodyPartDefinitions :: any do
		local slot: string = def.slot
		if not partsBySlot[slot] then
			partsBySlot[slot] = {}
		end
		table.insert(partsBySlot[slot], def)
	end
end

local function pickRandom(list: { any }): any
	return list[math.random(1, #list)]
end

local function resolveDefId(defId: string): any?
	return (BodyPartDefinitions :: any)[defId]
end

function BotService.makeBotSquad(
	targetPower: number,
	difficulty: string
): { { build: any, stats: any, name: string } }
	local squadMult = if difficulty == "tutorial" then 0.6 else (0.9 + 0.2 * math.random())
	local perCreaturePower = targetPower * squadMult / CombatBalance.SQUADS_PER_SIDE
	local result: { { build: any, stats: any, name: string } } = {}

	for i = 1, CombatBalance.SQUADS_PER_SIDE do
		local headDef = pickRandom(partsBySlot["Head"])
		local bodyDef = pickRandom(partsBySlot["Body"])
		local armsDef = pickRandom(partsBySlot["Arms"])
		local legsDef = pickRandom(partsBySlot["Legs"])
		local toppingDef: any? = if math.random() < 0.5 then pickRandom(partsBySlot["Topping"]) else nil

		local totalHp = headDef.baseStats.hp + bodyDef.baseStats.hp + armsDef.baseStats.hp + legsDef.baseStats.hp
		local totalAtk = headDef.baseStats.atk + bodyDef.baseStats.atk + armsDef.baseStats.atk + legsDef.baseStats.atk
		local totalSpd = headDef.baseStats.spd + bodyDef.baseStats.spd + armsDef.baseStats.spd + legsDef.baseStats.spd

		if toppingDef then
			totalHp += toppingDef.baseStats.hp
			totalAtk += toppingDef.baseStats.atk
			totalSpd += toppingDef.baseStats.spd
		end

		local rawPower = CombatBalance.getPowerScore(totalHp, totalAtk, totalSpd)
		local scale = perCreaturePower / math.max(rawPower, 1)

		local hp = math.max(1, math.floor(totalHp * scale))
		local atk = math.max(1, math.floor(totalAtk * scale))
		local spd = math.max(1, math.floor(totalSpd * scale))
		local power = CombatBalance.getPowerScore(hp, atk, spd)

		-- Collect unique traits from all parts
		local traitSet: { [string]: boolean } = {}
		for _, t in headDef.traitPool do
			traitSet[t] = true
		end
		for _, t in bodyDef.traitPool do
			traitSet[t] = true
		end
		for _, t in armsDef.traitPool do
			traitSet[t] = true
		end
		for _, t in legsDef.traitPool do
			traitSet[t] = true
		end
		if toppingDef then
			for _, t in toppingDef.traitPool do
				traitSet[t] = true
			end
		end
		local abilities: { string } = {}
		for t in traitSet do
			table.insert(abilities, t)
		end

		local rarity = if difficulty == "tutorial" then 1 else math.random(1, 3)

		local resolvedSlots: { [string]: any } = {
			Head = { defId = headDef.id, rarity = rarity },
			Body = { defId = bodyDef.id, rarity = rarity },
			Arms = { defId = armsDef.id, rarity = rarity },
			Legs = { defId = legsDef.id, rarity = rarity },
		}
		if toppingDef then
			resolvedSlots["Topping"] = { defId = toppingDef.id, rarity = rarity }
		end

		-- Build a CreatureBuild-shaped table for NameGenerator (uses defId as uuid)
		local nameSlots: { [string]: string? } = {
			Head = headDef.id,
			Body = bodyDef.id,
			Arms = armsDef.id,
			Legs = legsDef.id,
			Topping = if toppingDef then toppingDef.id else nil,
		}

		local seed = math.floor(os.clock() * 100000) + i
		local name = NameGenerator.generate({ Slots = nameSlots } :: any, resolveDefId, seed)

		table.insert(result, {
			build = { Slots = resolvedSlots },
			stats = { hp = hp, atk = atk, spd = spd, abilities = abilities, power = power },
			name = name,
		})
	end

	return result
end

function BotService.getBotPlotId(): string
	return BOT_PLOT_ID
end

function BotService.init(_deps: { [string]: any }) end

function BotService.start() end

return BotService
