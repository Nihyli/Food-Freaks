--!strict
local CombatBalance = require(script.Parent.defs.CombatBalance)
local RecipeSynergies = require(script.Parent.defs.RecipeSynergies)

local SynergyCore = {}

-- Example: burger_head (Rare, spicy) + noodle_body (Rare, sticky) + fork_arms (Rare, spicy) + drumstick_legs (Rare, spicy)
-- Base: hp=30+50+12+18=110, atk=25+15+50+15=105, spd=20+15+15+45=95
-- Rare mult 1.6: hp=176, atk=168, spd=152
-- 3x spicy → Inferno Aura: atk *= 1.2 → atk=201.6
-- power = 176/10 + 201.6*2 + 152 = 17.6 + 403.2 + 152 = 572.8

local CORE_SLOTS: { string } = { "Head", "Body", "Arms", "Legs" }
local ALL_SLOTS: { string } = { "Head", "Body", "Arms", "Legs", "Topping" }

function SynergyCore.computeStats(
	build: { Slots: { [string]: string? } },
	resolvePart: (uuid: string) -> (any?, number?, string?)
): { hp: number, atk: number, spd: number, abilities: { string }, power: number }
	local hp = 0
	local atk = 0
	local spd = 0
	local abilities: { string } = {}
	local traitCounts: { [string]: number } = {}

	local allCoreFilled = true
	for _, slot in CORE_SLOTS do
		if build.Slots[slot] == nil then
			allCoreFilled = false
			break
		end
	end

	for _, slotName in ALL_SLOTS do
		local uuid = build.Slots[slotName]
		if uuid then
			local partDef, rarityId, traitId = resolvePart(uuid)
			if partDef then
				local mult: number = CombatBalance.RARITY_MULTS[rarityId or 1] or 1
				local baseStats = partDef.baseStats
				hp += baseStats.hp * mult
				atk += baseStats.atk * mult
				spd += baseStats.spd * mult

				if traitId then
					traitCounts[traitId] = (traitCounts[traitId] or 0) + 1
				end
			end
		end
	end

	for _, rule in RecipeSynergies do
		local req = rule.requires
		if (traitCounts[req.traitId] or 0) >= req.count then
			local grants = rule.grants
			if grants.statMult then
				if grants.statMult.hp then
					hp *= grants.statMult.hp
				end
				if grants.statMult.atk then
					atk *= grants.statMult.atk
				end
				if grants.statMult.spd then
					spd *= grants.statMult.spd
				end
			end
			if grants.ability then
				table.insert(abilities, grants.ability)
			end
		end
	end

	local power: number = if allCoreFilled then CombatBalance.getPowerScore(hp, atk, spd) else 0

	return {
		hp = hp,
		atk = atk,
		spd = spd,
		abilities = abilities,
		power = power,
	}
end

return SynergyCore
