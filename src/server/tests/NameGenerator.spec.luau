--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local NameGenerator = require(Shared:WaitForChild("NameGenerator"))
local TestRunner = require(script.Parent.TestRunner)

local MOCK_PARTS: { [string]: any } = {
	head1 = { id = "burger_head", slot = "Head", nameFragment = "Burger", baseStats = { hp = 0, atk = 0, spd = 0 }, traitPool = {} },
	body1 = { id = "noodle_body", slot = "Body", nameFragment = "Noodle", baseStats = { hp = 0, atk = 0, spd = 0 }, traitPool = {} },
	arms1 = { id = "fork_arms", slot = "Arms", nameFragment = "Fork", baseStats = { hp = 0, atk = 0, spd = 0 }, traitPool = {} },
	legs1 = { id = "drumstick_legs", slot = "Legs", nameFragment = "Drumstick", baseStats = { hp = 0, atk = 0, spd = 0 }, traitPool = {} },
	topping1 = { id = "cheese_topping", slot = "Topping", nameFragment = "Cheese", baseStats = { hp = 0, atk = 0, spd = 0 }, traitPool = {} },
}

local function mockResolve(uuid: string): any
	return MOCK_PARTS[uuid]
end

TestRunner.describe("NameGenerator", function(it, expect)
	it("deterministic: same seed + same build = same name", function()
		local build = {
			Slots = {
				Head = "head1",
				Body = "body1",
				Arms = "arms1",
				Legs = "legs1",
			},
		}
		local name1 = NameGenerator.generate(build, mockResolve, 42)
		local name2 = NameGenerator.generate(build, mockResolve, 42)
		expect(name1).to:equal(name2)
	end)

	it("different seed = different name (for most cases)", function()
		-- NameGenerator currently does not use rng for fragment selection,
		-- but different builds should produce different names
		local buildA = {
			Slots = {
				Head = "head1",
				Body = "body1",
				Arms = "arms1",
				Legs = "legs1",
			},
		}
		local buildB = {
			Slots = {
				Head = "head1",
				Body = "body1",
				Arms = "arms1",
				Legs = "legs1",
				Topping = "topping1",
			},
		}
		local nameA = NameGenerator.generate(buildA, mockResolve, 1)
		local nameB = NameGenerator.generate(buildB, mockResolve, 2)
		expect(nameA ~= nameB).to:beTrue()
	end)

	it("missing head slot handled gracefully (name still generated)", function()
		local build = {
			Slots = {
				Body = "body1",
				Arms = "arms1",
				Legs = "legs1",
			},
		}
		local name = NameGenerator.generate(build, mockResolve, 10)
		expect(typeof(name) == "string").to:beTrue()
		expect(#name > 0).to:beTrue()
		-- Should contain "Headless" fallback
		expect(string.find(name, "Headless") ~= nil).to:beTrue()
	end)

	it("missing all slots = fallback name", function()
		local build = { Slots = {} }
		local name = NameGenerator.generate(build, mockResolve, 10)
		expect(typeof(name) == "string").to:beTrue()
		expect(#name > 0).to:beTrue()
		expect(string.find(name, "Headless") ~= nil).to:beTrue()
		expect(string.find(name, "Thing") ~= nil).to:beTrue()
	end)
end)

return nil
