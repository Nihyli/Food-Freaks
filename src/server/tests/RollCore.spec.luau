--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RollCore = require(Shared:WaitForChild("RollCore"))
local CombatBalance = require(Shared:WaitForChild("defs"):WaitForChild("CombatBalance"))
local BodyPartDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("BodyPartDefinitions"))
local TestRunner = require(script.Parent.TestRunner)

local WEIGHTS = CombatBalance.RARITY_WEIGHTS

TestRunner.describe("RollCore", function(it, expect)
	it("weights honored over 10k seeded rolls", function()
		local rng = Random.new(42)
		local counts: { [number]: number } = {}
		for i = 1, 6 do
			counts[i] = 0
		end
		local totalWeight = 0
		for _, w in WEIGHTS do
			totalWeight += w
		end

		local SAMPLES = 10000
		local pity = { Rare = 0, Epic = 0, Legendary = 0 }
		for _ = 1, SAMPLES do
			local result = RollCore.roll(rng, pity, WEIGHTS)
			counts[result.rarity] += 1
			RollCore.advancePity(pity, result.rarity)
		end

		for id = 1, 6 do
			local expectedFraction = WEIGHTS[id] / totalWeight
			local expectedCount = expectedFraction * SAMPLES
			local actual = counts[id]
			local lowerBound = expectedCount * 0.5
			local upperBound = expectedCount * 2.0
			expect(actual).to:beGreaterThan(lowerBound - 1)
			expect(actual).to:beLessThan(upperBound + 1)
		end
	end)

	it("pity forces Rare within 8 rolls", function()
		local rng = Random.new(99)
		local pity = { Rare = 7, Epic = 0, Legendary = 0 }
		local result = RollCore.roll(rng, pity, WEIGHTS)
		expect(result.rarity >= 3).to:beTrue()
		expect(result.forced).to:beTrue()
	end)

	it("pity forces Epic within 30 rolls", function()
		local rng = Random.new(101)
		local pity = { Rare = 0, Epic = 29, Legendary = 0 }
		local result = RollCore.roll(rng, pity, WEIGHTS)
		expect(result.rarity >= 4).to:beTrue()
		expect(result.forced).to:beTrue()
	end)

	it("pity forces Legendary within 90 rolls", function()
		local rng = Random.new(202)
		local pity = { Rare = 0, Epic = 0, Legendary = 89 }
		local result = RollCore.roll(rng, pity, WEIGHTS)
		expect(result.rarity >= 5).to:beTrue()
		expect(result.forced).to:beTrue()
	end)

	it("Rare pity resets Rare counter, increments Epic/Legendary", function()
		local pity = { Rare = 5, Epic = 10, Legendary = 20 }
		RollCore.advancePity(pity, 3)
		expect(pity.Rare).to:equal(0)
		expect(pity.Epic).to:equal(11)
		expect(pity.Legendary).to:equal(21)
	end)

	it("Epic pity resets Rare+Epic, increments Legendary", function()
		local pity = { Rare = 5, Epic = 10, Legendary = 20 }
		RollCore.advancePity(pity, 4)
		expect(pity.Rare).to:equal(0)
		expect(pity.Epic).to:equal(0)
		expect(pity.Legendary).to:equal(21)
	end)

	it("Legendary pity resets all counters", function()
		local pity = { Rare = 5, Epic = 10, Legendary = 20 }
		RollCore.advancePity(pity, 5)
		expect(pity.Rare).to:equal(0)
		expect(pity.Epic).to:equal(0)
		expect(pity.Legendary).to:equal(0)
	end)

	it("Common roll increments all counters", function()
		local pity = { Rare = 0, Epic = 0, Legendary = 0 }
		RollCore.advancePity(pity, 1)
		expect(pity.Rare).to:equal(1)
		expect(pity.Epic).to:equal(1)
		expect(pity.Legendary).to:equal(1)
	end)

	it("pickDefinition returns a valid def", function()
		local rng = Random.new(1)
		local def = RollCore.pickDefinition(rng, BodyPartDefinitions)
		expect(def ~= nil).to:beTrue()
		expect(typeof(def.id) == "string").to:beTrue()
		expect(typeof(def.baseStats) == "table").to:beTrue()
	end)

	it("pickTrait respects rarity-based trait chance", function()
		local rng = Random.new(7)
		local def = { traitPool = { "spicy", "frozen", "sticky" } }
		local traitHits = 0
		local SAMPLES = 1000
		for _ = 1, SAMPLES do
			local trait = RollCore.pickTrait(rng, def, 1)
			if trait ~= nil then
				traitHits += 1
			end
		end
		local hitRate = traitHits / SAMPLES
		expect(hitRate).to:beGreaterThan(0.10)
		expect(hitRate).to:beLessThan(0.45)
	end)

	it("pickTrait always grants for rarity 4+", function()
		local rng = Random.new(42)
		local def = { traitPool = { "sweet" } }
		for _ = 1, 50 do
			local trait = RollCore.pickTrait(rng, def, 4)
			expect(trait ~= nil).to:beTrue()
		end
	end)
end)

return nil
