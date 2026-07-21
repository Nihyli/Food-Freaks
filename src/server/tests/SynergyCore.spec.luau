--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local SynergyCore = require(Shared:WaitForChild("SynergyCore"))
local CombatBalance = require(Shared:WaitForChild("defs"):WaitForChild("CombatBalance"))
local TestRunner = require(script.Parent.TestRunner)

TestRunner.describe("SynergyCore", function(it, expect)
	it("hand-calc: known parts produce expected stats", function()
		local partData: { [string]: { def: any, rarity: number, trait: string? } } = {
			head = {
				def = { baseStats = { hp = 30, atk = 25, spd = 20 } },
				rarity = 3,
				trait = "spicy",
			},
			body = {
				def = { baseStats = { hp = 50, atk = 15, spd = 15 } },
				rarity = 3,
				trait = "sticky",
			},
			arms = {
				def = { baseStats = { hp = 12, atk = 50, spd = 15 } },
				rarity = 3,
				trait = "spicy",
			},
			legs = {
				def = { baseStats = { hp = 18, atk = 15, spd = 45 } },
				rarity = 3,
				trait = "spicy",
			},
		}

		local build = {
			Slots = {
				Head = "head",
				Body = "body",
				Arms = "arms",
				Legs = "legs",
			},
		}

		local function resolvePart(uuid: string): (any?, number?, string?)
			local data = partData[uuid]
			if data then
				return data.def, data.rarity, data.trait
			end
			return nil, nil, nil
		end

		local stats = SynergyCore.computeStats(build, resolvePart)

		local rareMult = CombatBalance.RARITY_MULTS[3]
		local baseHp = (30 + 50 + 12 + 18) * rareMult
		local baseAtk = (25 + 15 + 50 + 15) * rareMult
		local baseSpd = (20 + 15 + 15 + 45) * rareMult

		-- 3x spicy → Inferno Aura: atk *= 1.2
		local expectedAtk = baseAtk * 1.2

		expect(stats.hp).to:beCloseTo(baseHp, 0.1)
		expect(stats.atk).to:beCloseTo(expectedAtk, 0.1)
		expect(stats.spd).to:beCloseTo(baseSpd, 0.1)
		expect(stats.power).to:beGreaterThan(0)
	end)

	it("incomplete creature (missing core slot) → power = 0", function()
		local build = {
			Slots = {
				Head = "head",
				Body = "body",
				Arms = "arms",
			},
		}

		local function resolvePart(uuid: string): (any?, number?, string?)
			return { baseStats = { hp = 10, atk = 10, spd = 10 } }, 1, nil
		end

		local stats = SynergyCore.computeStats(build, resolvePart)
		expect(stats.power).to:equal(0)
	end)

	it("synergy at exactly 3 matching traits grants ability and stat mult", function()
		local partData: { [string]: { def: any, rarity: number, trait: string? } } = {
			h = { def = { baseStats = { hp = 10, atk = 10, spd = 10 } }, rarity = 1, trait = "sticky" },
			b = { def = { baseStats = { hp = 10, atk = 10, spd = 10 } }, rarity = 1, trait = "sticky" },
			a = { def = { baseStats = { hp = 10, atk = 10, spd = 10 } }, rarity = 1, trait = "sticky" },
			l = { def = { baseStats = { hp = 10, atk = 10, spd = 10 } }, rarity = 1, trait = nil },
		}

		local build = { Slots = { Head = "h", Body = "b", Arms = "a", Legs = "l" } }

		local function resolvePart(uuid: string): (any?, number?, string?)
			local data = partData[uuid]
			if data then
				return data.def, data.rarity, data.trait
			end
			return nil, nil, nil
		end

		local stats = SynergyCore.computeStats(build, resolvePart)
		-- 3x sticky → Glue Trap: hp *= 1.3
		local baseHp = 40 * CombatBalance.RARITY_MULTS[1]
		local expectedHp = baseHp * 1.3
		expect(stats.hp).to:beCloseTo(expectedHp, 0.1)

		local foundAbility = false
		for _, ab in stats.abilities do
			if ab == "Glue Trap" then
				foundAbility = true
			end
		end
		expect(foundAbility).to:beTrue()
	end)

	it("rarity multipliers applied correctly", function()
		local build = { Slots = { Head = "h", Body = "b", Arms = "a", Legs = "l" } }

		for rarityId = 1, 6 do
			local function resolvePart(_uuid: string): (any?, number?, string?)
				return { baseStats = { hp = 100, atk = 100, spd = 100 } }, rarityId, nil
			end

			local stats = SynergyCore.computeStats(build, resolvePart)
			local expectedPerSlot = 100 * CombatBalance.RARITY_MULTS[rarityId]
			local expectedTotal = expectedPerSlot * 4
			expect(stats.hp).to:beCloseTo(expectedTotal, 0.1)
			expect(stats.atk).to:beCloseTo(expectedTotal, 0.1)
			expect(stats.spd).to:beCloseTo(expectedTotal, 0.1)
		end
	end)
end)

return nil
