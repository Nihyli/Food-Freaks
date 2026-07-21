--!strict
local CombatBalance = require(script.Parent.defs.CombatBalance)

local RollCore = {}

function RollCore.roll(
	rng: Random,
	pity: { Rare: number, Epic: number, Legendary: number },
	weights: { [number]: number }
): { rarity: number, forced: boolean }
	local thresholds = CombatBalance.PITY_THRESHOLDS
	local forced = false
	local eligibleWeights: { [number]: number } = {}

	if pity.Legendary >= thresholds.LEGENDARY then
		forced = true
		for id = 5, 6 do
			if weights[id] and weights[id] > 0 then
				eligibleWeights[id] = weights[id]
			end
		end
	elseif pity.Epic >= thresholds.EPIC then
		forced = true
		for id = 4, 6 do
			if weights[id] and weights[id] > 0 then
				eligibleWeights[id] = weights[id]
			end
		end
	elseif pity.Rare >= thresholds.RARE then
		forced = true
		for id = 3, 6 do
			if weights[id] and weights[id] > 0 then
				eligibleWeights[id] = weights[id]
			end
		end
	end

	if forced then
		local total = 0
		for _, w in eligibleWeights do
			total += w
		end
		local roll = rng:NextNumber() * total
		local accum = 0
		for id, w in eligibleWeights do
			accum += w
			if roll <= accum then
				return { rarity = id, forced = true }
			end
		end
		for id, _ in eligibleWeights do
			return { rarity = id, forced = true }
		end
	end

	local total = 0
	for _, w in weights do
		total += w
	end
	local roll = rng:NextNumber() * total
	local accum = 0
	for id, w in weights do
		accum += w
		if roll <= accum then
			return { rarity = id, forced = false }
		end
	end

	for id, _ in weights do
		return { rarity = id, forced = false }
	end
	return { rarity = 1, forced = false }
end

function RollCore.pickDefinition(rng: Random, pool: { [string]: any }): any
	local keys: { string } = {}
	for k, _ in pool do
		table.insert(keys, k)
	end
	local idx = rng:NextInteger(1, #keys)
	return pool[keys[idx]]
end

function RollCore.pickTrait(rng: Random, def: any, rarity: number): string?
	local chance = CombatBalance.TRAIT_CHANCE[rarity] or 0.25
	if rng:NextNumber() > chance then
		return nil
	end
	local traitPool = def.traitPool
	if not traitPool or #traitPool == 0 then
		return nil
	end
	local idx = rng:NextInteger(1, #traitPool)
	return traitPool[idx]
end

function RollCore.advancePity(pity: { Rare: number, Epic: number, Legendary: number }, rarity: number)
	if rarity >= 5 then
		pity.Rare = 0
		pity.Epic = 0
		pity.Legendary = 0
	elseif rarity >= 4 then
		pity.Rare = 0
		pity.Epic = 0
		pity.Legendary += 1
	elseif rarity >= 3 then
		pity.Rare = 0
		pity.Epic += 1
		pity.Legendary += 1
	else
		pity.Rare += 1
		pity.Epic += 1
		pity.Legendary += 1
	end
end

return RollCore
