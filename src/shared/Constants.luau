--!strict
local Constants = {}

Constants.Remotes = {
	-- Client → Server intents
	RollPart = "RollPart",
	EquipPart = "EquipPart",
	UnequipPart = "UnequipPart",
	DiscardPart = "DiscardPart",
	RenameCreature = "RenameCreature",
	SetSquadOrder = "SetSquadOrder",
	CollectProduction = "CollectProduction",
	BankIngredients = "BankIngredients",
	BuyUpgrade = "BuyUpgrade",
	RequestTargets = "RequestTargets",
	StartRaid = "StartRaid",
	SquadCommand = "SquadCommand",
	ClaimQuest = "ClaimQuest",
	OnboardingStep = "OnboardingStep",

	-- Server → Client
	ProfileLoaded = "ProfileLoaded",
	CurrencyChanged = "CurrencyChanged",
	InventoryChanged = "InventoryChanged",
	CreatureChanged = "CreatureChanged",
	RollResult = "RollResult",
	BaseState = "BaseState",
	RaidTargets = "RaidTargets",
	RaidStateChanged = "RaidStateChanged",
	CombatEvents = "CombatEvents",
	RaidResult = "RaidResult",
	QuestUpdated = "QuestUpdated",
	Notify = "Notify",
	OnboardingState = "OnboardingState",
	DefenseReport = "DefenseReport",
	RequestLeaderboard = "RequestLeaderboard",
	LeaderboardData = "LeaderboardData",
	InviteAssist = "InviteAssist",
	AssistAccepted = "AssistAccepted",
	DefenseReportData = "DefenseReportData",
	RequestDefenseReport = "RequestDefenseReport",
}

Constants.SLOT_NAMES = { "Head", "Body", "Arms", "Legs", "Topping" }

Constants.RARITY_NAMES = {
	[1] = "Common",
	[2] = "Uncommon",
	[3] = "Rare",
	[4] = "Epic",
	[5] = "Legendary",
	[6] = "Mythic",
}

Constants.RARITY_COLORS = {
	[1] = Color3.fromRGB(180, 180, 180), -- gray
	[2] = Color3.fromRGB(80, 200, 80),   -- green
	[3] = Color3.fromRGB(60, 130, 255),  -- blue
	[4] = Color3.fromRGB(170, 70, 220),  -- purple
	[5] = Color3.fromRGB(255, 200, 40),  -- gold
	[6] = Color3.fromRGB(255, 50, 50),   -- red-hot
}

Constants.RATE_LIMIT_WINDOW = 10
Constants.RATE_LIMIT_MAX = 30
Constants.RATE_LIMIT_KICK_AFTER = 5

Constants.RAID_DURATION = 150
Constants.PART_CAP = 200

return Constants
