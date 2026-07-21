--!strict
local TestRunner = {}

type ExpectChain = {
	to: {
		equal: (self: any, expected: any) -> (),
		beTrue: (self: any) -> (),
		beFalse: (self: any) -> (),
		beNil: (self: any) -> (),
		beGreaterThan: (self: any, n: number) -> (),
		beLessThan: (self: any, n: number) -> (),
		beCloseTo: (self: any, n: number, tolerance: number?) -> (),
	},
}

type ItFn = (name: string, fn: () -> ()) -> ()
type ExpectFn = (value: any) -> ExpectChain
type DescribeFn = (name: string, fn: (it: ItFn, expect: ExpectFn) -> ()) -> ()

type TestCase = { name: string, fn: () -> () }
type Suite = { name: string, tests: { TestCase } }

local suites: { Suite } = {}

local function makeExpect(value: any): ExpectChain
	local chain: any = {}
	chain.to = {}

	chain.to.equal = function(_self: any, expected: any)
		if value ~= expected then
			error(`Expected {tostring(expected)}, got {tostring(value)}`, 3)
		end
	end

	chain.to.beTrue = function(_self: any)
		if value ~= true then
			error(`Expected true, got {tostring(value)}`, 3)
		end
	end

	chain.to.beFalse = function(_self: any)
		if value ~= false then
			error(`Expected false, got {tostring(value)}`, 3)
		end
	end

	chain.to.beNil = function(_self: any)
		if value ~= nil then
			error(`Expected nil, got {tostring(value)}`, 3)
		end
	end

	chain.to.beGreaterThan = function(_self: any, n: number)
		if typeof(value) ~= "number" or value <= n then
			error(`Expected {tostring(value)} > {tostring(n)}`, 3)
		end
	end

	chain.to.beLessThan = function(_self: any, n: number)
		if typeof(value) ~= "number" or value >= n then
			error(`Expected {tostring(value)} < {tostring(n)}`, 3)
		end
	end

	chain.to.beCloseTo = function(_self: any, n: number, tolerance: number?)
		local tol = tolerance or 0.01
		if typeof(value) ~= "number" or math.abs(value - n) > tol then
			error(`Expected {tostring(value)} within {tol} of {n}`, 3)
		end
	end

	return chain :: ExpectChain
end

function TestRunner.describe(name: string, fn: (it: ItFn, expect: ExpectFn) -> ())
	local suite: Suite = { name = name, tests = {} }

	local function it(testName: string, testFn: () -> ())
		table.insert(suite.tests, { name = testName, fn = testFn })
	end

	fn(it, makeExpect)
	table.insert(suites, suite)
end

function TestRunner.runAll(): { passed: number, failed: number, total: number }
	local passed = 0
	local failed = 0

	for _, suite in suites do
		print(`[Tests] ── {suite.name} ──`)
		for _, test in suite.tests do
			local ok, err = pcall(test.fn)
			if ok then
				passed += 1
				print(`[Tests]   ✓ {test.name}`)
			else
				failed += 1
				warn(`[Tests]   ✗ {test.name}: {err}`)
			end
		end
	end

	local total = passed + failed
	print(`[Tests] {passed} passed, {failed} failed out of {total} total`)

	suites = {}
	return { passed = passed, failed = failed, total = total }
end

return TestRunner
