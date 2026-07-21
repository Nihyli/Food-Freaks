--!strict
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

if not RunService:IsStudio() then
	return
end

if ServerScriptService:GetAttribute("RunTests") ~= true then
	return
end

local TestRunner = require(script.Parent.TestRunner)

require(script.Parent["RollCore.spec"])
require(script.Parent["SynergyCore.spec"])
require(script.Parent["CombatMath.spec"])
require(script.Parent["LootMath.spec"])
require(script.Parent["TableUtil.spec"])
require(script.Parent["NameGenerator.spec"])

local results = TestRunner.runAll()
print(`[Tests] {results.passed} passed, {results.failed} failed out of {results.total} total`)
