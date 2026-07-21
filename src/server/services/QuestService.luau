--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local QuestDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("QuestDefinitions"))

local QuestService = {}

local deps: { [string]: any } = nil :: any

local QUEST_KINDS: { [string]: string } = {
	roll_parts = "roll",
	win_raid = "raid_win",
	bank_ingredients = "bank",
	equip_full = "equip_full",
	use_commands = "commands",
}

local KIND_TO_QUESTS: { [string]: { string } } = {}
do
	for questId, kind in QUEST_KINDS do
		if not KIND_TO_QUESTS[kind] then
			KIND_TO_QUESTS[kind] = {}
		end
		table.insert(KIND_TO_QUESTS[kind], questId)
	end
end

local ONBOARDING_QUEUE: { { defId: string, rarity: number } } = {
	{ defId = "burger_head", rarity = 1 },
	{ defId = "noodle_body", rarity = 1 },
	{ defId = "fork_arms", rarity = 3 },
	{ defId = "drumstick_legs", rarity = 1 },
	{ defId = "cheese_topping", rarity = 2 },
}

local FIRST_ROLLS_GOAL = 5
local CREATURE_BONUS = 50
local RAID_BONUS = 100
local PROFILE_POLL_ATTEMPTS = 100
local PROFILE_POLL_INTERVAL = 0.1

local function getProfile(player: Player): { [string]: any }?
	return deps.DataService.getProfile(player)
end

local function waitForProfile(player: Player): { [string]: any }?
	for _ = 1, PROFILE_POLL_ATTEMPTS do
		local profile = getProfile(player)
		if profile then
			return profile
		end
		if not player.Parent then
			return nil
		end
		task.wait(PROFILE_POLL_INTERVAL)
	end
	return nil
end

local function fireQuestUpdated(player: Player)
	local profile = getProfile(player)
	if not profile then
		return
	end
	deps.Network.fireClient(Constants.Remotes.QuestUpdated, player, profile.Quests.Daily)
end

local function fireCurrencyChanged(player: Player)
	local profile = getProfile(player)
	if not profile then
		return
	end
	deps.Network.fireClient(Constants.Remotes.CurrencyChanged, player, {
		ingredients = profile.Ingredients,
		unbanked = profile.Unbanked,
		trophies = profile.Trophies,
	})
end

local function fireOnboardingState(player: Player, payload: { stepId: string }?)
	deps.Network.fireClient(Constants.Remotes.OnboardingState, player, payload)
end

local function resetDailyQuests(player: Player)
	local profile = getProfile(player)
	if not profile then
		return
	end

	profile.Quests.Daily = {}
	local today = (os.date("!*t") :: any).yday :: number
	profile.Quests.LastReset = today

	for questId in QuestDefinitions do
		profile.Quests.Daily[questId] = { p = 0, c = false }
	end

	deps.DataService.markDirty(player)
end

local function checkDailyReset(player: Player)
	local profile = getProfile(player)
	if not profile then
		return
	end

	local today = (os.date("!*t") :: any).yday :: number
	if profile.Quests.LastReset ~= today then
		resetDailyQuests(player)
	end
end

local function completeOnboarding(player: Player, bonus: number)
	local profile = getProfile(player)
	if not profile then
		return
	end

	profile.Onboarding.Done = true
	if bonus > 0 then
		profile.Unbanked += bonus
		fireCurrencyChanged(player)
	end
	deps.DataService.markDirty(player)
	fireOnboardingState(player, nil)
end

local function advanceToStep(player: Player, nextStep: string, bonus: number)
	local profile = getProfile(player)
	if not profile then
		return
	end

	profile.Onboarding.Step = nextStep
	if bonus > 0 then
		profile.Unbanked += bonus
		fireCurrencyChanged(player)
	end
	deps.DataService.markDirty(player)
	fireOnboardingState(player, { stepId = nextStep })
end

local function checkOnboarding(player: Player)
	local profile = getProfile(player)
	if not profile or profile.Onboarding.Done then
		return
	end

	local step: string = profile.Onboarding.Step

	if step == "welcome" then
		if deps.RngService and deps.RngService.setForcedQueue then
			local queue: { { defId: string, rarity: number, traitId: string? } } = {}
			for _, entry in ONBOARDING_QUEUE do
				table.insert(queue, { defId = entry.defId, rarity = entry.rarity })
			end
			deps.RngService.setForcedQueue(player, queue)
		end
	end

	fireOnboardingState(player, { stepId = step })
end

function QuestService.addProgress(player: Player, kind: string, amount: number)
	local profile = getProfile(player)
	if not profile then
		return
	end

	local questIds = KIND_TO_QUESTS[kind]
	if not questIds then
		return
	end

	local changed = false
	for _, questId in questIds do
		local quest = profile.Quests.Daily[questId]
		local def = QuestDefinitions[questId]
		if quest and def and not quest.c then
			local oldP: number = quest.p
			if oldP < def.goal then
				quest.p = math.min(oldP + amount, def.goal)
				changed = true
			end
		end
	end

	if changed then
		fireQuestUpdated(player)
		deps.DataService.markDirty(player)
	end

	if not profile.Onboarding.Done then
		local step: string = profile.Onboarding.Step
		if step == "first_rolls" and kind == "roll" and profile.Stats.Rolls >= FIRST_ROLLS_GOAL then
			advanceToStep(player, "first_creature", 0)
		elseif step == "first_creature" and kind == "equip_full" then
			advanceToStep(player, "first_raid", CREATURE_BONUS)
		elseif step == "first_raid" and kind == "raid_win" then
			completeOnboarding(player, RAID_BONUS)
		end
	end
end

function QuestService.checkOnboarding(player: Player)
	checkOnboarding(player)
end

function QuestService.init(initDeps: { [string]: any })
	deps = initDeps

	deps.Network.register({
		name = Constants.Remotes.ClaimQuest,
		rateLimit = { window = 10, max = 5 },
		handler = function(player: Player, questId: any)
			if typeof(questId) ~= "string" then
				return
			end

			local profile = getProfile(player)
			if not profile then
				return
			end

			local def = QuestDefinitions[questId]
			if not def then
				return
			end

			local quest = profile.Quests.Daily[questId]
			if not quest then
				return
			end

			if quest.p < def.goal then
				return
			end

			if quest.c then
				return
			end

			profile.Unbanked += def.reward
			quest.c = true
			deps.DataService.markDirty(player)

			fireCurrencyChanged(player)
			fireQuestUpdated(player)
		end,
	})

	deps.Network.register({
		name = Constants.Remotes.OnboardingStep,
		rateLimit = { window = 30, max = 10 },
		handler = function(player: Player, stepAction: any)
			if typeof(stepAction) ~= "string" then
				return
			end

			local profile = getProfile(player)
			if not profile or profile.Onboarding.Done then
				return
			end

			if stepAction == "skip" then
				completeOnboarding(player, 0)
				return
			end

			local currentStep: string = profile.Onboarding.Step
			if currentStep == "welcome" and stepAction == "begin" then
				advanceToStep(player, "first_rolls", 0)
			end
		end,
	})
end

function QuestService.start()
	local function onPlayerReady(player: Player)
		task.spawn(function()
			local profile = waitForProfile(player)
			if not profile then
				return
			end

			checkDailyReset(player)
			fireQuestUpdated(player)

			if not profile.Onboarding.Done then
				checkOnboarding(player)
			end
		end)
	end

	Players.PlayerAdded:Connect(onPlayerReady)
	for _, player in Players:GetPlayers() do
		onPlayerReady(player)
	end
end

return QuestService
