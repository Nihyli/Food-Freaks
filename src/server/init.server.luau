--!strict
local Players = game:GetService("Players")

-- Net
local Network = require(script.net.Network)

-- Services
local DataService = require(script.services.DataService)
local RngService = require(script.services.RngService)
local EconomyService = require(script.services.EconomyService)
local InventoryService = require(script.services.InventoryService)
local CreatureService = require(script.services.CreatureService)
local BaseService = require(script.services.BaseService)
local CombatService = require(script.services.CombatService)
local BotService = require(script.services.BotService)
local MatchService = require(script.services.MatchService)
local RaidService = require(script.services.RaidService)
local QuestService = require(script.services.QuestService)
local AnalyticsService = require(script.services.AnalyticsService)
local LeaderboardService = require(script.services.LeaderboardService)

-- World
local WorldBuilder = require(script.world.WorldBuilder)
local CreatureFactory = require(script.world.CreatureFactory)

type Module = {
	init: (deps: { [string]: any }) -> (),
	start: () -> (),
}

local deps: { [string]: any } = {
	Network = Network,
	DataService = DataService,
	RngService = RngService,
	EconomyService = EconomyService,
	InventoryService = InventoryService,
	CreatureService = CreatureService,
	BaseService = BaseService,
	CombatService = CombatService,
	BotService = BotService,
	MatchService = MatchService,
	RaidService = RaidService,
	QuestService = QuestService,
	AnalyticsService = AnalyticsService,
	LeaderboardService = LeaderboardService,
	WorldBuilder = WorldBuilder,
	CreatureFactory = CreatureFactory,
}

local BOOT_ORDER: { { name: string, module: Module } } = {
	{ name = "DataService", module = DataService },
	{ name = "Network", module = Network },
	{ name = "RngService", module = RngService },
	{ name = "EconomyService", module = EconomyService },
	{ name = "InventoryService", module = InventoryService },
	{ name = "CreatureService", module = CreatureService },
	{ name = "BaseService", module = BaseService },
	{ name = "CombatService", module = CombatService },
	{ name = "BotService", module = BotService },
	{ name = "MatchService", module = MatchService },
	{ name = "RaidService", module = RaidService },
	{ name = "QuestService", module = QuestService },
	{ name = "AnalyticsService", module = AnalyticsService },
	{ name = "LeaderboardService", module = LeaderboardService },
	{ name = "WorldBuilder", module = WorldBuilder },
	{ name = "CreatureFactory", module = CreatureFactory },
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

do
	local ok, err = xpcall(WorldBuilder.build, debug.traceback)
	if not ok then
		warn(`[Boot] WorldBuilder.build failed: {err}`)
	end
end

local function onPlayerAdded(player: Player)
	local ok1, err1 = xpcall(DataService.loadPlayer, debug.traceback, player)
	if not ok1 then
		warn(`[Boot] DataService.loadPlayer failed for {player.Name}: {err1}`)
	end

	local ok2, err2 = xpcall(BaseService.onPlayerAdded, debug.traceback, player)
	if not ok2 then
		warn(`[Boot] BaseService.onPlayerAdded failed for {player.Name}: {err2}`)
	end
end

local function onPlayerRemoving(player: Player)
	local ok1, err1 = xpcall(DataService.unloadPlayer, debug.traceback, player)
	if not ok1 then
		warn(`[Boot] DataService.unloadPlayer failed for {player.Name}: {err1}`)
	end

	local ok2, err2 = xpcall(BaseService.onPlayerRemoved, debug.traceback, player)
	if not ok2 then
		warn(`[Boot] BaseService.onPlayerRemoved failed for {player.Name}: {err2}`)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

print("[Boot] server ready")
