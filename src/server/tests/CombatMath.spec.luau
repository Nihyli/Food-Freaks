--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatMath = require(Shared:WaitForChild("CombatMath"))
local CombatBalance = require(Shared:WaitForChild("defs"):WaitForChild("CombatBalance"))
local TestRunner = require(script.Parent.TestRunner)

TestRunner.describe("CombatMath", function(it, expect)
	it("damage within bounds for non-crit", function()
		local atk = 100
		local minDmg = atk * CombatBalance.DAMAGE_ROLL_MIN
		local maxDmg = atk * CombatBalance.DAMAGE_ROLL_MAX

		local rng = Random.new(12345)
		for _ = 1, 200 do
			local dmg, isCrit = CombatMath.hitDamage(rng, atk)
			if not isCrit then
				expect(dmg).to:beGreaterThan(minDmg - 0.01)
				expect(dmg).to:beLessThan(maxDmg + 0.01)
			end
		end
	end)

	it("crit rate ~10% over 10k samples (within 8-12%)", function()
		local rng = Random.new(777)
		local crits = 0
		local SAMPLES = 10000
		for _ = 1, SAMPLES do
			local _, isCrit = CombatMath.hitDamage(rng, 100)
			if isCrit then
				crits += 1
			end
		end
		local rate = crits / SAMPLES
		expect(rate).to:beGreaterThan(0.08 - 0.001)
		expect(rate).to:beLessThan(0.12 + 0.001)
	end)

	it("crit damage = 1.5x base", function()
		local atk = 100
		local rng = Random.new(1)
		local foundCrit = false
		for _ = 1, 500 do
			local dmg, isCrit = CombatMath.hitDamage(rng, atk)
			if isCrit then
				local maxCritDmg = atk * CombatBalance.DAMAGE_ROLL_MAX * CombatBalance.CRIT_MULT
				expect(dmg).to:beLessThan(maxCritDmg + 0.01)
				expect(dmg).to:beGreaterThan(atk * CombatBalance.DAMAGE_ROLL_MIN * CombatBalance.CRIT_MULT - 0.01)
				foundCrit = true
				break
			end
		end
		expect(foundCrit).to:beTrue()
	end)

	it("attack period: spd=0 → 2.2", function()
		local period = CombatMath.attackPeriod(0)
		expect(period).to:beCloseTo(2.2, 0.001)
	end)

	it("attack period: spd=100 → 0.6 (clamped)", function()
		local period = CombatMath.attackPeriod(100)
		expect(period).to:beCloseTo(0.6, 0.001)
	end)

	it("attack period: spd=50 → 1.2", function()
		local period = CombatMath.attackPeriod(50)
		expect(period).to:beCloseTo(1.2, 0.001)
	end)

	it("rollStatus respects chance", function()
		local traitDef = { status = { chance = 0.30 } }
		local rng = Random.new(555)
		local hits = 0
		local SAMPLES = 5000
		for _ = 1, SAMPLES do
			if CombatMath.rollStatus(rng, traitDef) then
				hits += 1
			end
		end
		local rate = hits / SAMPLES
		expect(rate).to:beGreaterThan(0.22)
		expect(rate).to:beLessThan(0.38)
	end)
end)

return nil
