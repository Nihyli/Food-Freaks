--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TableUtil = require(Shared:WaitForChild("util"):WaitForChild("TableUtil"))
local TestRunner = require(script.Parent.TestRunner)

TestRunner.describe("TableUtil", function(it, expect)
	it("reconcile fills missing nested keys without overwriting existing data", function()
		local target = { a = 1, nested = { x = 10 } }
		local template = { a = 999, b = 2, nested = { x = 999, y = 20 } }

		local result = TableUtil.reconcile(target, template)
		expect(result.a).to:equal(1)
		expect(result.b).to:equal(2)
		expect(result.nested.x).to:equal(10)
		expect(result.nested.y).to:equal(20)
	end)

	it("deepCopy produces isolated copy", function()
		local original = { a = 1, nested = { b = 2 } }
		local copy = TableUtil.deepCopy(original)

		expect(copy.a).to:equal(1)
		expect(copy.nested.b).to:equal(2)

		copy.a = 99
		copy.nested.b = 99
		expect(original.a).to:equal(1)
		expect(original.nested.b).to:equal(2)
	end)

	it("keys returns all keys", function()
		local t = { alpha = 1, bravo = 2, charlie = 3 }
		local k = TableUtil.keys(t)
		expect(#k).to:equal(3)

		local keySet: { [any]: boolean } = {}
		for _, key in k do
			keySet[key] = true
		end
		expect(keySet["alpha"]).to:beTrue()
		expect(keySet["bravo"]).to:beTrue()
		expect(keySet["charlie"]).to:beTrue()
	end)

	it("count returns correct count", function()
		local t = { a = 1, b = 2, c = 3, d = 4 }
		expect(TableUtil.count(t)).to:equal(4)
		expect(TableUtil.count({})).to:equal(0)
	end)
end)

return nil
