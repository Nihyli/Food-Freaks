--!strict
local EconomyBalance = {}

EconomyBalance.ROLL_COST = 25

EconomyBalance.PRODUCTION_BASE_PER_MINUTE = 4
EconomyBalance.PRODUCTION_GROWTH = 1.35
EconomyBalance.OFFLINE_CAP_HOURS = 8
EconomyBalance.PENDING_CAP_MULT = 240

EconomyBalance.VAULT_BASE_CAP = 500
EconomyBalance.VAULT_GROWTH = 1.6

EconomyBalance.UPGRADE_PRODUCTION_BASE_COST = 100
EconomyBalance.UPGRADE_VAULT_BASE_COST = 80
EconomyBalance.UPGRADE_COST_GROWTH = 1.9
EconomyBalance.UPGRADE_MAX_LEVEL = 10

EconomyBalance.STEAL_PERCENT = 0.35
EconomyBalance.STEAL_BASE = 400
EconomyBalance.STEAL_PER_LEVEL = 100

EconomyBalance.LOOT_PER_CREATURE_KILL = 0.20
EconomyBalance.LOOT_PANTRY_DESTROYED = 1.00

EconomyBalance.SHIELD_AFTER_RAID_SECONDS = 15 * 60
EconomyBalance.SHIELD_LOGIN_SECONDS = 5 * 60
EconomyBalance.SAME_ATTACKER_LOCKOUT_SECONDS = 10 * 60

function EconomyBalance.getProductionPerMinute(level: number): number
	return EconomyBalance.PRODUCTION_BASE_PER_MINUTE * EconomyBalance.PRODUCTION_GROWTH ^ (level - 1)
end

function EconomyBalance.getPendingCap(level: number): number
	return EconomyBalance.PENDING_CAP_MULT * level
end

function EconomyBalance.getVaultCap(level: number): number
	return EconomyBalance.VAULT_BASE_CAP * EconomyBalance.VAULT_GROWTH ^ (level - 1)
end

function EconomyBalance.getProductionUpgradeCost(level: number): number
	return math.floor(EconomyBalance.UPGRADE_PRODUCTION_BASE_COST * EconomyBalance.UPGRADE_COST_GROWTH ^ level)
end

function EconomyBalance.getVaultUpgradeCost(level: number): number
	return math.floor(EconomyBalance.UPGRADE_VAULT_BASE_COST * EconomyBalance.UPGRADE_COST_GROWTH ^ level)
end

function EconomyBalance.getStealCap(defenderUnbanked: number, attackerProductionLevel: number): number
	local percentCap = EconomyBalance.STEAL_PERCENT * defenderUnbanked
	local flatCap = EconomyBalance.STEAL_BASE + EconomyBalance.STEAL_PER_LEVEL * attackerProductionLevel
	return math.min(percentCap, flatCap)
end

function EconomyBalance.getLootFromKill(stealCap: number): number
	return stealCap * EconomyBalance.LOOT_PER_CREATURE_KILL
end

function EconomyBalance.getLootFromPantry(stealCap: number): number
	return stealCap * EconomyBalance.LOOT_PANTRY_DESTROYED
end

return EconomyBalance
