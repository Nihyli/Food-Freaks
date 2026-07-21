--!strict
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local LeaderboardService = {}

local deps: { [string]: any } = nil :: any

local DATASTORE_NAME = "FF_Trophies_v1"
local WRITE_THROTTLE_SECONDS = 60
local CACHE_TTL_SECONDS = 120
local LEADERBOARD_COOLDOWN = 5
local TOP_COUNT = 50
local BOARD_DISPLAY_COUNT = 10
local RAID_FREQUENCY_WINDOW = 600
local MAX_RAIDS_PER_WINDOW = 6
local MAX_SAME_PAIR_WINS_PER_DAY = 3
local LOOT_FLOOR = 50

type LeaderboardEntry = { userId: number, name: string, trophies: number }

local orderedStore: OrderedDataStore? = nil
local inMemoryStore: { [string]: number } = {}
local useInMemory = false
local studioWarned = false

local lastWriteTime: { [number]: number } = {}
local cachedTop: { LeaderboardEntry }? = nil
local cachedTopTime: number = 0

local raidTimestamps: { [number]: { number } } = {}

local boardPart: Part? = nil
local boardGui: SurfaceGui? = nil

local function getOrderedStore(): OrderedDataStore?
	if orderedStore then
		return orderedStore
	end
	if useInMemory then
		return nil
	end

	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(DATASTORE_NAME)
	end)
	if ok and store then
		orderedStore = store
		return store
	end

	useInMemory = true
	if not studioWarned then
		studioWarned = true
		warn("[LeaderboardService] OrderedDataStore unavailable — using in-memory fallback")
	end
	return nil
end

local function updateTrophies(player: Player)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	local userId = player.UserId
	local now = os.clock()
	local lastWrite = lastWriteTime[userId]
	if lastWrite and (now - lastWrite) < WRITE_THROTTLE_SECONDS then
		return
	end

	local trophies: number = profile.Trophies
	local store = getOrderedStore()
	if store then
		local ok, err = pcall(function()
			(store :: OrderedDataStore):SetAsync(tostring(userId), trophies)
		end)
		if not ok then
			warn("[LeaderboardService] SetAsync failed for " .. player.Name .. ": " .. tostring(err))
			return
		end
	else
		inMemoryStore[tostring(userId)] = trophies
	end

	lastWriteTime[userId] = now
end

local function getTop(count: number): { LeaderboardEntry }
	local now = os.clock()
	if cachedTop and (now - cachedTopTime) < CACHE_TTL_SECONDS then
		local result: { LeaderboardEntry } = {}
		for i = 1, math.min(count, #cachedTop) do
			table.insert(result, cachedTop[i])
		end
		return result
	end

	local entries: { LeaderboardEntry } = {}
	local store = getOrderedStore()

	if store then
		local ok, pages = pcall(function()
			return (store :: OrderedDataStore):GetSortedAsync(false, count)
		end)
		if ok and pages then
			local pageData = pages:GetCurrentPage()
			for _, entry in pageData do
				local userId = tonumber(entry.key)
				if userId then
					local name = "Player"
					local nameOk, fetchedName = pcall(function()
						return Players:GetNameFromUserIdAsync(userId)
					end)
					if nameOk and fetchedName then
						name = fetchedName
					end
					table.insert(entries, {
						userId = userId,
						name = name,
						trophies = entry.value,
					})
				end
			end
		else
			warn("[LeaderboardService] GetSortedAsync failed: " .. tostring(pages))
		end
	else
		local sorted: { { key: string, value: number } } = {}
		for key, value in inMemoryStore do
			table.insert(sorted, { key = key, value = value })
		end
		table.sort(sorted, function(a, b)
			return a.value > b.value
		end)
		for i = 1, math.min(count, #sorted) do
			local item = sorted[i]
			local userId = tonumber(item.key)
			if userId then
				local name = "Player"
				local player = Players:GetPlayerByUserId(userId)
				if player then
					name = player.DisplayName
				end
				table.insert(entries, {
					userId = userId,
					name = name,
					trophies = item.value,
				})
			end
		end
	end

	cachedTop = entries
	cachedTopTime = now
	return entries
end

local function updateBoardGui()
	if not boardGui then
		return
	end

	local container = boardGui:FindFirstChild("Container")
	if not container or not container:IsA("Frame") then
		return
	end

	for _, child in container:GetChildren() do
		if child:IsA("TextLabel") and child.Name ~= "Title" then
			child:Destroy()
		end
	end

	local entries = getTop(BOARD_DISPLAY_COUNT)
	for i, entry in entries do
		local label = Instance.new("TextLabel")
		label.Name = "Entry" .. tostring(i)
		label.Size = UDim2.new(1, -20, 0, 28)
		label.Position = UDim2.new(0, 10, 0, 40 + (i - 1) * 30)
		label.BackgroundTransparency = if i % 2 == 0 then 0.8 else 0.9
		label.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		label.BorderSizePixel = 0
		label.Text = string.format("#%d  %s  —  %d", i, entry.name, entry.trophies)
		label.TextColor3 = Color3.fromRGB(50, 50, 50)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 16
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = container
	end
end

local function createBoardInPlaza()
	local foodCourt = Workspace:FindFirstChild("FoodCourt")
	if not foodCourt then
		return
	end

	local existing = foodCourt:FindFirstChild("LeaderboardBoard")
	if existing then
		if existing:IsA("Part") then
			boardPart = existing
			local gui = existing:FindFirstChildOfClass("SurfaceGui")
			if gui then
				boardGui = gui
			end
		end
		return
	end

	local part = Instance.new("Part")
	part.Name = "LeaderboardBoard"
	part.Size = Vector3.new(12, 8, 1)
	part.Position = Vector3.new(0, 6, -20)
	part.Anchored = true
	part.CanCollide = true
	part.Color = Color3.fromRGB(60, 60, 70)
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = foodCourt

	local gui = Instance.new("SurfaceGui")
	gui.Name = "LeaderboardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Parent = part

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.new(1, 0, 1, 0)
	container.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	container.BorderSizePixel = 0
	container.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = container

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -20, 0, 36)
	title.Position = UDim2.new(0, 10, 0, 4)
	title.BackgroundTransparency = 1
	title.Text = "TROPHY LEADERBOARD"
	title.TextColor3 = Color3.fromRGB(255, 200, 40)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 22
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Parent = container

	boardPart = part
	boardGui = gui
end

function LeaderboardService.checkRaidFrequency(player: Player): boolean
	local userId = player.UserId
	local now = os.clock()
	local timestamps = raidTimestamps[userId]
	if not timestamps then
		return true
	end

	local cutoff = now - RAID_FREQUENCY_WINDOW
	local recent: { number } = {}
	for _, t in timestamps do
		if t > cutoff then
			table.insert(recent, t)
		end
	end
	raidTimestamps[userId] = recent

	return #recent < MAX_RAIDS_PER_WINDOW
end

function LeaderboardService.recordRaid(player: Player)
	local userId = player.UserId
	if not raidTimestamps[userId] then
		raidTimestamps[userId] = {}
	end
	table.insert(raidTimestamps[userId], os.clock())
end

function LeaderboardService.checkAltFarming(attackerUserId: number, defenderUserId: number): boolean
	local defenderPlayer = Players:GetPlayerByUserId(defenderUserId)
	if not defenderPlayer then
		return true
	end

	local profile = deps.DataService.getProfile(defenderPlayer)
	if not profile then
		return true
	end

	local raidLog = profile.RaidLog :: { any }
	local todayDate = os.date("!*t")
	local todayKey = string.format("%d-%02d-%02d", todayDate.year, todayDate.month, todayDate.day)

	local count = 0
	for _, entry in raidLog do
		if entry.attackerUserId == attackerUserId then
			local entryDate = os.date("!*t", entry.time or 0)
			local entryKey = string.format("%d-%02d-%02d", entryDate.year, entryDate.month, entryDate.day)
			if entryKey == todayKey and entry.won == false then
				count += 1
			end
		end
	end

	return count < MAX_SAME_PAIR_WINS_PER_DAY
end

function LeaderboardService.applyLootFloor(defenderProfile: { [string]: any }, lootAmount: number): number
	local unbanked: number = defenderProfile.Unbanked
	local remaining = unbanked - lootAmount
	if remaining < LOOT_FLOOR then
		local adjusted = math.max(0, unbanked - LOOT_FLOOR)
		return adjusted
	end
	return lootAmount
end

function LeaderboardService.cleanupPlayer(player: Player)
	local userId = player.UserId
	lastWriteTime[userId] = nil
	raidTimestamps[userId] = nil

	updateTrophies(player)
end

function LeaderboardService.init(initDeps: { [string]: any })
	deps = initDeps

	if RunService:IsStudio() then
		local ok, _ = pcall(function()
			return DataStoreService:GetOrderedDataStore(DATASTORE_NAME)
		end)
		if not ok then
			useInMemory = true
			if not studioWarned then
				studioWarned = true
				warn("[LeaderboardService] OrderedDataStore unavailable in Studio — using in-memory fallback")
			end
		end
	end

	deps.Network.register({
		name = Constants.Remotes.RequestLeaderboard,
		cooldown = LEADERBOARD_COOLDOWN,
		handler = function(player: Player)
			local entries = getTop(TOP_COUNT)
			deps.Network.fireClient(Constants.Remotes.LeaderboardData, player, entries)
		end,
	})

	Players.PlayerRemoving:Connect(function(player: Player)
		LeaderboardService.cleanupPlayer(player)
	end)
end

function LeaderboardService.start()
	createBoardInPlaza()
	updateBoardGui()

	task.spawn(function()
		while true do
			task.wait(CACHE_TTL_SECONDS)

			for _, player in Players:GetPlayers() do
				updateTrophies(player)
			end

			cachedTop = nil
			cachedTopTime = 0
			updateBoardGui()
		end
	end)
end

return LeaderboardService
