--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LootMath = require(Shared:WaitForChild("LootMath"))
local TestRunner = require(script.Parent.TestRunner)

TestRunner.describe("LootMath", function(it, expect)
	it("steal cap = min(35% of unbanked, 400+100*level)", function()
		expect(LootMath.stealCap(10000, 1)).to:equal(500)
		expect(LootMath.stealCap(10000, 5)).to:equal(900)
		expect(LootMath.stealCap(1000, 1)).to:equal(350)
		expect(LootMath.stealCap(100, 10)).to:equal(35)
	end)

	it("partial loot: 1 kill = 20%, pantry = 100%, capped at stealCap", function()
		local cap = 500
		local lootOneKill = LootMath.partialLoot(cap, 1, false)
		expect(lootOneKill).to:equal(math.floor(0.20 * cap))

		local lootPantry = LootMath.partialLoot(cap, 0, true)
		expect(lootPantry).to:equal(cap)

		local lootManyKills = LootMath.partialLoot(cap, 10, false)
		expect(lootManyKills).to:equal(cap)
	end)

	it("trophy clamps: win delta between 5 and 40", function()
		local atkDelta, _ = LootMath.trophyDelta(1000, 1000, true)
		expect(atkDelta).to:beGreaterThan(4)
		expect(atkDelta).to:beLessThan(41)

		local bigWinDelta, _ = LootMath.trophyDelta(100, 1000, true)
		expect(bigWinDelta).to:equal(40)

		local smallWinDelta, _ = LootMath.trophyDelta(1000, 100, true)
		expect(smallWinDelta).to:equal(5)
	end)

	it("loss = -10 attacker, +10 defender", function()
		local atkDelta, defDelta = LootMath.trophyDelta(500, 500, false)
		expect(atkDelta).to:equal(-10)
		expect(defDelta).to:equal(10)
	end)

	it("bot trophy: +8 win, -4 loss", function()
		expect(LootMath.botTrophyDelta(true)).to:equal(8)
		expect(LootMath.botTrophyDelta(false)).to:equal(-4)
	end)

	it("botLootReward = 30% of cap", function()
		expect(LootMath.botLootReward(1000)).to:equal(300)
		expect(LootMath.botLootReward(500)).to:equal(150)
	end)
end)

return nil
