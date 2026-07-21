--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local EconomyBalance = require(Shared:WaitForChild("defs"):WaitForChild("EconomyBalance"))

local EconomyService = {}

local deps: { [string]: any } = nil :: any

local function fireCurrencyChanged(player: Player)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end
	deps.Network.fireClient(Constants.Remotes.CurrencyChanged, player, {
		ingredients = profile.Ingredients,
		unbanked = profile.Unbanked,
		trophies = profile.Trophies,
	})
end

local function fireBaseState(player: Player)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end
	deps.Network.fireClient(Constants.Remotes.BaseState, player, {
		productionLevel = profile.Base.ProductionLevel,
		vaultLevel = profile.Base.VaultLevel,
		pendingProduction = EconomyService.pendingProduction(profile),
		upgrades = {},
		shieldUntil = profile.ShieldUntil,
	})
end

function EconomyService.pendingProduction(profile: { [string]: any }): number
	local level: number = profile.Base.ProductionLevel
	local lastCollect: number = profile.Base.LastCollect
	local now = os.time()
	local elapsed = math.max(0, now - lastCollect)
	local rate = EconomyBalance.getProductionPerMinute(level)
	local cap = EconomyBalance.getPendingCap(level)
	local produced = (elapsed / 60) * rate
	return math.clamp(math.floor(produced), 0, cap)
end

function EconomyService.computeOfflineProduction(player: Player)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	local level: number = profile.Base.ProductionLevel
	local lastCollect: number = profile.Base.LastCollect
	local now = os.time()
	local elapsed = math.max(0, now - lastCollect)

	local offlineCapSeconds = EconomyBalance.OFFLINE_CAP_HOURS * 3600
	elapsed = math.min(elapsed, offlineCapSeconds)

	local rate = EconomyBalance.getProductionPerMinute(level)
	local cap = EconomyBalance.getPendingCap(level)
	local produced = math.clamp(math.floor((elapsed / 60) * rate), 0, cap)

	profile.Unbanked += produced
	profile.Base.LastCollect = now
	deps.DataService.markDirty(player)

	fireCurrencyChanged(player)
end

function EconomyService.collectProduction(player: Player)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	local pending = EconomyService.pendingProduction(profile)
	if pending <= 0 then
		return
	end

	profile.Unbanked += pending
	profile.Base.LastCollect = os.time()
	deps.DataService.markDirty(player)

	fireCurrencyChanged(player)
	fireBaseState(player)
end

function EconomyService.bankIngredients(player: Player)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	local unbanked: number = profile.Unbanked
	if unbanked <= 0 then
		return
	end

	local vaultCap = EconomyBalance.getVaultCap(profile.Base.VaultLevel)
	local currentBanked: number = profile.Ingredients
	local space = math.max(0, vaultCap - currentBanked)
	local toBank = math.min(unbanked, space)

	if toBank <= 0 then
		return
	end

	profile.Unbanked -= toBank
	profile.Ingredients += toBank
	deps.DataService.markDirty(player)

	if deps.QuestService and deps.QuestService.addProgress then
		deps.QuestService.addProgress(player, "bank", toBank)
	end

	fireCurrencyChanged(player)
end

function EconomyService.spend(player: Player, amount: number, allowUnbanked: boolean): boolean
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return false
	end

	if amount <= 0 then
		return true
	end

	if allowUnbanked then
		local total: number = profile.Unbanked + profile.Ingredients
		if total < amount then
			return false
		end
		local fromUnbanked = math.min(profile.Unbanked :: number, amount)
		local fromBanked = amount - fromUnbanked
		profile.Unbanked -= fromUnbanked
		profile.Ingredients -= fromBanked
	else
		if (profile.Ingredients :: number) < amount then
			return false
		end
		profile.Ingredients -= amount
	end

	deps.DataService.markDirty(player)
	fireCurrencyChanged(player)
	return true
end

function EconomyService.transferSteal(defender: Player, attacker: Player, amount: number)
	local defProfile = deps.DataService.getProfile(defender)
	local atkProfile = deps.DataService.getProfile(attacker)
	if not defProfile or not atkProfile then
		return
	end

	local actual = math.min(defProfile.Unbanked :: number, amount)
	if actual <= 0 then
		return
	end

	defProfile.Unbanked -= actual
	atkProfile.Unbanked += actual
	defProfile.Stats.TotalLost += actual
	atkProfile.Stats.TotalStolen += actual

	deps.DataService.markDirty(defender)
	deps.DataService.markDirty(attacker)

	fireCurrencyChanged(defender)
	fireCurrencyChanged(attacker)
end

local function handleBuyUpgrade(player: Player, upgradeId: string)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	if upgradeId ~= "production" and upgradeId ~= "vault" then
		return
	end

	local currentLevel: number
	local cost: number

	if upgradeId == "production" then
		currentLevel = profile.Base.ProductionLevel
		cost = EconomyBalance.getProductionUpgradeCost(currentLevel)
	else
		currentLevel = profile.Base.VaultLevel
		cost = EconomyBalance.getVaultUpgradeCost(currentLevel)
	end

	if currentLevel >= EconomyBalance.UPGRADE_MAX_LEVEL then
		return
	end

	local success = EconomyService.spend(player, cost, false)
	if not success then
		return
	end

	if upgradeId == "production" then
		profile.Base.ProductionLevel += 1
	else
		profile.Base.VaultLevel += 1
		local plotId = deps.BaseService.getPlot(player)
		if plotId then
			deps.BaseService.updatePantryHp(plotId, profile.Base.VaultLevel)
		end
	end

	deps.DataService.markDirty(player)
	fireBaseState(player)
end

function EconomyService.init(initDeps: { [string]: any })
	deps = initDeps

	deps.Network.register({
		name = Constants.Remotes.CollectProduction,
		cooldown = 1,
		handler = function(player: Player)
			EconomyService.collectProduction(player)
		end,
	})

	deps.Network.register({
		name = Constants.Remotes.BankIngredients,
		cooldown = 1,
		handler = function(player: Player)
			EconomyService.bankIngredients(player)
		end,
	})

	deps.Network.register({
		name = Constants.Remotes.BuyUpgrade,
		cooldown = 5,
		handler = function(player: Player, upgradeId: any)
			if typeof(upgradeId) ~= "string" then
				return
			end
			handleBuyUpgrade(player, upgradeId)
		end,
	})
end

function EconomyService.start()
end

return EconomyService
