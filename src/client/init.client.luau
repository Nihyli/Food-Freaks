--!strict
-- Net
local Net = require(script.net.Net)

-- Controllers
local UIController = require(script.controllers.UIController)
local InputController = require(script.controllers.InputController)
local BuilderController = require(script.controllers.BuilderController)
local RollController = require(script.controllers.RollController)
local BaseHudController = require(script.controllers.BaseHudController)
local RaidHudController = require(script.controllers.RaidHudController)
local SquadCommandController = require(script.controllers.SquadCommandController)
local EffectsController = require(script.controllers.EffectsController)
local AudioController = require(script.controllers.AudioController)
local OnboardingController = require(script.controllers.OnboardingController)
local MobileController = require(script.controllers.MobileController)

type Module = {
	init: (deps: { [string]: any }) -> (),
	start: () -> (),
}

local deps: { [string]: any } = {
	Net = Net,
	UIController = UIController,
	InputController = InputController,
	BuilderController = BuilderController,
	RollController = RollController,
	BaseHudController = BaseHudController,
	RaidHudController = RaidHudController,
	SquadCommandController = SquadCommandController,
	EffectsController = EffectsController,
	AudioController = AudioController,
	OnboardingController = OnboardingController,
	MobileController = MobileController,
}

local BOOT_ORDER: { { name: string, module: Module } } = {
	{ name = "Net", module = Net },
	{ name = "UIController", module = UIController },
	{ name = "InputController", module = InputController },
	{ name = "BuilderController", module = BuilderController },
	{ name = "RollController", module = RollController },
	{ name = "BaseHudController", module = BaseHudController },
	{ name = "RaidHudController", module = RaidHudController },
	{ name = "SquadCommandController", module = SquadCommandController },
	{ name = "EffectsController", module = EffectsController },
	{ name = "AudioController", module = AudioController },
	{ name = "OnboardingController", module = OnboardingController },
	{ name = "MobileController", module = MobileController },
}

for _, entry in BOOT_ORDER do
	local ok, err = xpcall(entry.module.init, debug.traceback, deps)
	if not ok then
		warn(`[Boot] Failed to init {entry.name}: {err}`)
	end
end

for _, entry in BOOT_ORDER do
	local ok, err = xpcall(entry.module.start, debug.traceback)
	if not ok then
		warn(`[Boot] Failed to start {entry.name}: {err}`)
	end
end

print("[Boot] client controllers initialized")

Net.onceProfileLoaded(function()
	print("[Boot] client ready")
end)
