--!strict
local CombatBalance = {}

CombatBalance.RARITY_WEIGHTS = {
	[1] = 45,
	[2] = 27,
	[3] = 16,
	[4] = 8,
	[5] = 3.5,
	[6] = 0.5,
}

CombatBalance.RARITY_MULTS = {
	[1] = 1.0,
	[2] = 1.25,
	[3] = 1.6,
	[4] = 2.1,
	[5] = 2.8,
	[6] = 4.0,
}

CombatBalance.TRAIT_CHANCE = {
	[1] = 0.25,
	[2] = 0.25,
	[3] = 0.50,
	[4] = 1.00,
	[5] = 1.00,
	[6] = 1.00,
}

CombatBalance.PITY_THRESHOLDS = {
	RARE = 8,
	EPIC = 30,
	LEGENDARY = 90,
}

CombatBalance.CRIT_CHANCE = 0.10
CombatBalance.CRIT_MULT = 1.5
CombatBalance.DAMAGE_ROLL_MIN = 0.9
CombatBalance.DAMAGE_ROLL_MAX = 1.1
CombatBalance.ATTACK_PERIOD_BASE = 2.2
CombatBalance.ATTACK_PERIOD_SPD_DIVISOR = 50
CombatBalance.ATTACK_PERIOD_MIN = 0.6
CombatBalance.RAID_DURATION = 150
CombatBalance.SQUADS_PER_SIDE = 3

CombatBalance.TROPHY_WIN_BASE = 20
CombatBalance.TROPHY_DIFF_DIVISOR = 10
CombatBalance.TROPHY_WIN_MIN = 5
CombatBalance.TROPHY_WIN_MAX = 40
CombatBalance.TROPHY_LOSS_ATTACKER = 10
CombatBalance.TROPHY_DEFENSE_WIN = 10

CombatBalance.DISCARD_REFUND_MULT = 0.4

function CombatBalance.getDamage(atk: number, randValue: number): number
	return atk
		* (
			CombatBalance.DAMAGE_ROLL_MIN
			+ (CombatBalance.DAMAGE_ROLL_MAX - CombatBalance.DAMAGE_ROLL_MIN) * randValue
		)
end

function CombatBalance.getAttackPeriod(spd: number): number
	return math.max(
		CombatBalance.ATTACK_PERIOD_MIN,
		CombatBalance.ATTACK_PERIOD_BASE - spd / CombatBalance.ATTACK_PERIOD_SPD_DIVISOR
	)
end

function CombatBalance.getPowerScore(hp: number, atk: number, spd: number): number
	return hp / 10 + atk * 2 + spd
end

function CombatBalance.getDiscardRefund(rarityId: number, rollCost: number): number
	local mult = CombatBalance.RARITY_MULTS[rarityId] or 1
	return math.floor(rollCost * CombatBalance.DISCARD_REFUND_MULT * mult)
end

function CombatBalance.getRollOddsTable(pity: number): { [string]: number }
	local RARE_PITY = CombatBalance.PITY_THRESHOLDS.RARE
	local EPIC_PITY = CombatBalance.PITY_THRESHOLDS.EPIC
	local LEGENDARY_PITY = CombatBalance.PITY_THRESHOLDS.LEGENDARY

	local weights = {
		Common = CombatBalance.RARITY_WEIGHTS[1],
		Uncommon = CombatBalance.RARITY_WEIGHTS[2],
		Rare = CombatBalance.RARITY_WEIGHTS[3],
		Epic = CombatBalance.RARITY_WEIGHTS[4],
		Legendary = CombatBalance.RARITY_WEIGHTS[5],
		Mythic = CombatBalance.RARITY_WEIGHTS[6],
	}

	if pity >= LEGENDARY_PITY - 1 then
		weights.Common = 0
		weights.Uncommon = 0
		weights.Rare = 0
		weights.Epic = 0
		local remaining = weights.Legendary + weights.Mythic
		weights.Legendary = (weights.Legendary / remaining) * 100
		weights.Mythic = (weights.Mythic / remaining) * 100
	elseif pity >= EPIC_PITY - 1 then
		weights.Common = 0
		weights.Uncommon = 0
		weights.Rare = 0
		local remaining = weights.Epic + weights.Legendary + weights.Mythic
		weights.Epic = (weights.Epic / remaining) * 100
		weights.Legendary = (weights.Legendary / remaining) * 100
		weights.Mythic = (weights.Mythic / remaining) * 100
	elseif pity >= RARE_PITY - 1 then
		weights.Common = 0
		weights.Uncommon = 0
		local remaining = weights.Rare + weights.Epic + weights.Legendary + weights.Mythic
		weights.Rare = (weights.Rare / remaining) * 100
		weights.Epic = (weights.Epic / remaining) * 100
		weights.Legendary = (weights.Legendary / remaining) * 100
		weights.Mythic = (weights.Mythic / remaining) * 100
	else
		local total = weights.Common
			+ weights.Uncommon
			+ weights.Rare
			+ weights.Epic
			+ weights.Legendary
			+ weights.Mythic
		weights.Common = (weights.Common / total) * 100
		weights.Uncommon = (weights.Uncommon / total) * 100
		weights.Rare = (weights.Rare / total) * 100
		weights.Epic = (weights.Epic / total) * 100
		weights.Legendary = (weights.Legendary / total) * 100
		weights.Mythic = (weights.Mythic / total) * 100
	end

	return weights
end

return CombatBalance
