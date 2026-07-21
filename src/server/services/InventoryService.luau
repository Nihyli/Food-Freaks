--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CombatBalance = require(Shared:WaitForChild("defs"):WaitForChild("CombatBalance"))
local EconomyBalance = require(Shared:WaitForChild("defs"):WaitForChild("EconomyBalance"))

local PART_CAP = Constants.PART_CAP

local InventoryService = {}

local deps: { [string]: any } = nil :: any

function InventoryService.init(initDeps: { [string]: any })
	deps = initDeps

	deps.Network.register({
		name = Constants.Remotes.DiscardPart,
		handler = function(player: Player, data: { uuid: string? })
			if not data or typeof(data.uuid) ~= "string" then
				return
			end
			InventoryService._handleDiscard(player, data.uuid :: string)
		end,
		cooldown = 0.3,
	})
end

function InventoryService.start()
end

function InventoryService.addPart(player: Player, instance: { [string]: any }): boolean
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return false
	end

	if profile.PartCount >= PART_CAP then
		deps.Network.fireClient(Constants.Remotes.Notify, player, {
			type = "error",
			message = "Inventory full!",
		})
		return false
	end

	profile.Parts[instance.uuid] = {
		d = instance.d,
		r = instance.r,
		t = instance.t,
		o = instance.o,
	}
	profile.PartCount += 1

	deps.Network.fireClient(Constants.Remotes.InventoryChanged, player, { added = { instance } })
	deps.Network.fireClient(Constants.Remotes.CurrencyChanged, player, {
		Ingredients = profile.Ingredients,
		Unbanked = profile.Unbanked,
	})

	deps.DataService.markDirty(player)
	return true
end

function InventoryService.removePart(player: Player, uuid: string)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	if not profile.Parts[uuid] then
		return
	end

	profile.Parts[uuid] = nil
	profile.PartCount -= 1

	deps.Network.fireClient(Constants.Remotes.InventoryChanged, player, { removed = { uuid } })
	deps.DataService.markDirty(player)
end

function InventoryService.getPart(player: Player, uuid: string): any?
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return nil
	end

	local stored = profile.Parts[uuid]
	if not stored then
		return nil
	end

	return {
		uuid = uuid,
		d = stored.d,
		r = stored.r,
		t = stored.t,
		o = stored.o,
	}
end

function InventoryService._handleDiscard(player: Player, uuid: string)
	local profile = deps.DataService.getProfile(player)
	if not profile then
		return
	end

	local part = profile.Parts[uuid]
	if not part then
		return
	end

	for _, creature in profile.Creatures do
		for _, equippedUuid in creature.Slots do
			if equippedUuid == uuid then
				deps.Network.fireClient(Constants.Remotes.Notify, player, {
					type = "error",
					message = "Cannot discard an equipped part!",
				})
				return
			end
		end
	end

	local refund = math.floor(
		EconomyBalance.ROLL_COST * CombatBalance.DISCARD_REFUND_MULT * (CombatBalance.RARITY_MULTS[part.r] or 1)
	)

	InventoryService.removePart(player, uuid)

	profile.Unbanked = (profile.Unbanked or 0) + refund
	deps.Network.fireClient(Constants.Remotes.CurrencyChanged, player, {
		Ingredients = profile.Ingredients,
		Unbanked = profile.Unbanked,
	})
	deps.DataService.markDirty(player)
end

return InventoryService
