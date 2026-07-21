--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CombatBalance = require(Shared:WaitForChild("defs"):WaitForChild("CombatBalance"))
local EconomyBalance = require(Shared:WaitForChild("defs"):WaitForChild("EconomyBalance"))
local RollCore = require(Shared:WaitForChild("RollCore"))
local BodyPartDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("BodyPartDefinitions"))

local RngService = {}

local deps: { [string]: any } = nil :: any
local serverRng: Random = Random.new()
local forcedQueues: { [number]: { { defId: string, rarity: number, traitId: string? } } } = {}

function RngService.init(initDeps: { [string]: any })
	deps = initDeps

	deps.Network.register({
		name = Constants.Remotes.RollPart,
		handler = function(player: Player)
			RngService.doRoll(player)
		end,
		cooldown = 0.8,
	})
end

function RngService.start()
end

function RngService.setForcedQueue(player: Player, queue: { { defId: string, rarity: number, traitId: string? } })
	forcedQueues[player.UserId] = queue
end

function RngService.doRoll(player: Player): any?
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return nil
	end

	local partInstance: { [string]: any }

	local queue = forcedQueues[player.UserId]
	if queue and #queue > 0 then
		local entry = table.remove(queue, 1) :: { defId: string, rarity: number, traitId: string? }
		if #queue == 0 then
			forcedQueues[player.UserId] = nil
		end

		partInstance = {
			uuid = HttpService:GenerateGUID(false),
			d = entry.defId,
			r = entry.rarity,
			t = entry.traitId,
			o = os.time(),
		}
	else
		if deps.EconomyService and deps.EconomyService.spend then
			local success = deps.EconomyService.spend(player, EconomyBalance.ROLL_COST, true)
			if not success then
				deps.Network.fireClient(Constants.Remotes.Notify, player, {
					type = "error",
					message = "Not enough ingredients!",
				})
				return nil
			end
		end

		local result = RollCore.roll(serverRng, profile.Pity, CombatBalance.RARITY_WEIGHTS)
		local rarity = result.rarity

		local def = RollCore.pickDefinition(serverRng, BodyPartDefinitions)
		local traitId = RollCore.pickTrait(serverRng, def, rarity)

		partInstance = {
			uuid = HttpService:GenerateGUID(false),
			d = def.id,
			r = rarity,
			t = traitId,
			o = os.time(),
		}
	end

	local added = deps.InventoryService.addPart(player, partInstance)
	if not added then
		if deps.EconomyService and deps.EconomyService.spend then
			local refundProfile = deps.DataService.getProfile(player)
			if refundProfile then
				refundProfile.Unbanked = (refundProfile.Unbanked or 0) + EconomyBalance.ROLL_COST
				deps.DataService.markDirty(player)
				deps.Network.fireClient(Constants.Remotes.CurrencyChanged, player, {
					Ingredients = refundProfile.Ingredients,
					Unbanked = refundProfile.Unbanked,
				})
			end
		end
		return nil
	end

	profile.RecipeIndex[partInstance.d] = true
	profile.Stats.Rolls += 1

	RollCore.advancePity(profile.Pity, partInstance.r)

	deps.Network.fireClient(Constants.Remotes.RollResult, player, {
		part = partInstance,
		odds = CombatBalance.getRollOddsTable(profile.Pity),
	})

	if deps.QuestService and deps.QuestService.addProgress then
		deps.QuestService.addProgress(player, "roll", 1)
	end

	deps.DataService.markDirty(player)

	return partInstance
end

return RngService
