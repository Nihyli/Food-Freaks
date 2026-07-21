--!strict
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TableUtil = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("util"):WaitForChild("TableUtil"))
local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local DATASTORE_NAME = "FoodFreaks_v1"
local AUTOSAVE_INTERVAL = 120
local RETRY_DELAYS = { 1, 2, 4 }
local LOGIN_SHIELD_SECONDS = 300
local BIND_CLOSE_DEADLINE = 25

local TEMPLATE = {
	SchemaVersion = 1,
	Ingredients = 0,
	Unbanked = 0,
	Trophies = 0,
	Parts = {},
	PartCount = 0,
	Creatures = {
		{ Slots = { Head = nil :: string?, Body = nil :: string?, Arms = nil :: string?, Legs = nil :: string?, Topping = nil :: string? } },
		{ Slots = { Head = nil :: string?, Body = nil :: string?, Arms = nil :: string?, Legs = nil :: string?, Topping = nil :: string? } },
		{ Slots = { Head = nil :: string?, Body = nil :: string?, Arms = nil :: string?, Legs = nil :: string?, Topping = nil :: string? } },
	},
	SquadOrder = { 1, 2, 3 },
	Base = { ProductionLevel = 1, VaultLevel = 1, LastCollect = 0 },
	ShieldUntil = 0,
	Pity = { Rare = 0, Epic = 0, Legendary = 0 },
	RecipeIndex = {},
	Quests = { Daily = {}, LastReset = 0 },
	Onboarding = { Done = false, Step = "welcome" },
	Stats = { Rolls = 0, RaidsWon = 0, RaidsLost = 0, TotalStolen = 0, TotalLost = 0, JoinedAt = 0, Playtime = 0 },
	RaidLog = {},
	Settings = { Music = true, Sfx = true },
}

local MIGRATIONS: { [number]: (profile: { [string]: any }) -> () } = {}

local DataService = {}

local deps: { [string]: any } = nil :: any
local dataStore: DataStore? = nil
local profiles: { [number]: { [string]: any } } = {}
local dirtyFlags: { [number]: boolean } = {}
local inMemoryOnly = false
local studioWarned = false

local function keyFor(player: Player): string
	return "p_" .. tostring(player.UserId)
end

local function isNaN(value: any): boolean
	if typeof(value) ~= "number" then
		return false
	end
	return value ~= value
end

local function hasNaN(t: any, path: string): string?
	if typeof(t) == "number" then
		if t ~= t then
			return path
		end
	elseif typeof(t) == "table" then
		for k, v in t :: any do
			local result = hasNaN(v, path .. "." .. tostring(k))
			if result then
				return result
			end
		end
	end
	return nil
end

local function countKeys(t: { [string]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function validateProfile(profile: { [string]: any }, playerName: string): (boolean, string?)
	local nanField = hasNaN(profile, "profile")
	if nanField then
		return false, "NaN detected at " .. nanField
	end

	local actualPartCount = countKeys(profile.Parts)
	if profile.PartCount ~= actualPartCount then
		return false, "PartCount mismatch: stored " .. tostring(profile.PartCount) .. " vs actual " .. tostring(actualPartCount)
	end

	local creatures = profile.Creatures :: { any }
	for i, creature in creatures do
		local slots = creature.Slots :: { [string]: any }
		for slotName, uuid in slots do
			if uuid ~= nil then
				if (profile.Parts :: { [string]: any })[uuid] == nil then
					return false, "Creature " .. tostring(i) .. " slot " .. slotName .. " references missing part " .. tostring(uuid)
				end
			end
		end
	end

	return true, nil
end

local function saveWithRetries(key: string, profile: { [string]: any }): (boolean, string?)
	if inMemoryOnly or not dataStore then
		return true, nil
	end
	for attempt = 1, #RETRY_DELAYS + 1 do
		local ok, err = pcall(function()
			(dataStore :: DataStore):SetAsync(key, profile)
		end)
		if ok then
			return true, nil
		end
		if attempt <= #RETRY_DELAYS then
			task.wait(RETRY_DELAYS[attempt])
		else
			return false, err
		end
	end
	return false, "exhausted retries"
end

local function applyMigrations(profile: { [string]: any })
	local version = profile.SchemaVersion :: number
	while MIGRATIONS[version] do
		MIGRATIONS[version](profile)
		version += 1
		profile.SchemaVersion = version
	end
end

function DataService.init(initDeps: { [string]: any })
	deps = initDeps

	if RunService:IsStudio() then
		local ok, store = pcall(function()
			return DataStoreService:GetDataStore(DATASTORE_NAME)
		end)
		if ok and store then
			dataStore = store
		else
			inMemoryOnly = true
			if not studioWarned then
				studioWarned = true
				warn("[DataService] DataStore API unavailable in Studio — using in-memory fallback")
			end
		end
	else
		dataStore = DataStoreService:GetDataStore(DATASTORE_NAME)
	end

	game:BindToClose(function()
		local remaining = 0
		for userId, profile in profiles do
			remaining += 1
			task.spawn(function()
				local player = Players:GetPlayerByUserId(userId)
				local name = if player then player.Name else "UserId:" .. tostring(userId)
				local valid, reason = validateProfile(profile, name)
				if not valid then
					warn("[DataService] Skipping save for " .. name .. ": " .. (reason :: string))
				else
					local ok, err = saveWithRetries(keyFor({ UserId = userId } :: any), profile)
					if not ok then
						warn("[DataService] BindToClose save failed for " .. name .. ": " .. tostring(err))
					end
				end
				remaining -= 1
			end)
		end

		local deadline = os.clock() + BIND_CLOSE_DEADLINE
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

function DataService.start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for userId, profile in profiles do
				local player = Players:GetPlayerByUserId(userId)
				if player then
					local name = player.Name
					local valid, reason = validateProfile(profile, name)
					if not valid then
						warn("[DataService] Skipping save for " .. name .. ": " .. (reason :: string))
					else
						local ok, err = saveWithRetries(keyFor(player), profile)
						if not ok then
							warn("[DataService] Autosave failed for " .. name .. ": " .. tostring(err))
						end
					end
				end
				task.wait(1)
			end
		end
	end)
end

function DataService.loadPlayer(player: Player)
	local key = keyFor(player)
	local data: { [string]: any }? = nil

	if inMemoryOnly then
		data = TableUtil.deepCopy(TEMPLATE)
	else
		local loaded = false
		for attempt = 1, #RETRY_DELAYS + 1 do
			local ok, result = pcall(function()
				return (dataStore :: DataStore):GetAsync(key)
			end)
			if not player.Parent then
				return
			end
			if ok then
				data = result :: any
				loaded = true
				break
			end
			if attempt <= #RETRY_DELAYS then
				warn("[DataService] Load attempt " .. tostring(attempt) .. " failed for " .. player.Name .. ": " .. tostring(result))
				task.wait(RETRY_DELAYS[attempt])
				if not player.Parent then
					return
				end
			end
		end
		if not loaded then
			player:Kick("Couldn't load your kitchen. Please rejoin.")
			return
		end
	end

	if data == nil then
		data = TableUtil.deepCopy(TEMPLATE)
	end

	local profile = data :: { [string]: any }
	TableUtil.reconcile(profile, TEMPLATE)
	applyMigrations(profile)

	if profile.Stats.JoinedAt == 0 then
		profile.Stats.JoinedAt = os.time()
	end

	profile.ShieldUntil = math.max(os.time() + LOGIN_SHIELD_SECONDS, profile.ShieldUntil)

	profiles[player.UserId] = profile
	dirtyFlags[player.UserId] = false

	if deps.EconomyService and deps.EconomyService.computeOfflineProduction then
		deps.EconomyService.computeOfflineProduction(player)
	end

	if not player.Parent then
		profiles[player.UserId] = nil
		dirtyFlags[player.UserId] = nil
		return
	end

	deps.Network.fireClient(Constants.Remotes.ProfileLoaded, player, profile)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local trophiesValue = Instance.new("IntValue")
	trophiesValue.Name = "Trophies"
	trophiesValue.Value = profile.Trophies
	trophiesValue.Parent = leaderstats
	leaderstats.Parent = player
end

function DataService.unloadPlayer(player: Player)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end

	local name = player.Name
	local valid, reason = validateProfile(profile, name)
	if not valid then
		warn("[DataService] Skipping save for " .. name .. ": " .. (reason :: string))
	else
		local ok, err = saveWithRetries(keyFor(player), profile)
		if not ok then
			warn("[DataService] Unload save failed for " .. name .. ": " .. tostring(err))
		end
	end

	profiles[player.UserId] = nil
	dirtyFlags[player.UserId] = nil
	deps.Network.cleanupPlayer(player)
end

function DataService.getProfile(player: Player): any?
	return profiles[player.UserId]
end

function DataService.markDirty(player: Player)
	if profiles[player.UserId] then
		dirtyFlags[player.UserId] = true
	end
end

function DataService.syncLeaderstats(player: Player)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	local trophiesValue = leaderstats:FindFirstChild("Trophies")
	if trophiesValue and trophiesValue:IsA("IntValue") then
		(trophiesValue :: IntValue).Value = profile.Trophies
	end
end

return DataService
