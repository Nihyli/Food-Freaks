--!strict
local LootMath = {}

function LootMath.stealCap(defenderUnbanked: number, attackerProductionLevel: number): number
	return math.min(0.35 * defenderUnbanked, 400 + 100 * attackerProductionLevel)
end

function LootMath.partialLoot(stealCap: number, defenderKills: number, pantryDestroyed: boolean): number
	local loot = defenderKills * 0.20 * stealCap
	if pantryDestroyed then
		loot = stealCap
	end
	return math.floor(math.min(loot, stealCap))
end

function LootMath.trophyDelta(attackerTrophies: number, defenderTrophies: number, won: boolean): (number, number)
	if won then
		local attackerDelta = math.clamp(
			20 + math.floor((defenderTrophies - attackerTrophies) / 10),
			5,
			40
		)
		return attackerDelta, 0
	end
	return -10, 10
end

function LootMath.botTrophyDelta(won: boolean): number
	if won then
		return 8
	end
	return -4
end

function LootMath.botLootReward(stealCap: number): number
	return math.floor(0.30 * stealCap)
end

return LootMath
