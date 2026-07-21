--!strict
local CombatBalance = require(script.Parent.defs.CombatBalance)

local CombatMath = {}

function CombatMath.hitDamage(rng: Random, atk: number): (number, boolean)
	local damage = CombatBalance.getDamage(atk, rng:NextNumber())
	local isCrit = rng:NextNumber() < CombatBalance.CRIT_CHANCE
	if isCrit then
		damage *= CombatBalance.CRIT_MULT
	end
	return damage, isCrit
end

function CombatMath.attackPeriod(spd: number): number
	return CombatBalance.getAttackPeriod(spd)
end

function CombatMath.rollStatus(rng: Random, traitDef: any): boolean
	return rng:NextNumber() < traitDef.status.chance
end

return CombatMath
