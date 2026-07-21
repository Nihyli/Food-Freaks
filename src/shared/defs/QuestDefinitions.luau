--!strict
export type QuestDefinition = {
	id: string,
	displayName: string,
	description: string,
	goal: number,
	reward: number,
}

local QuestDefinitions: { [string]: QuestDefinition } = {
	roll_parts = {
		id = "roll_parts",
		displayName = "Lucky Roller",
		description = "Roll 5 parts.",
		goal = 5,
		reward = 75,
	},
	win_raid = {
		id = "win_raid",
		displayName = "Raider",
		description = "Win 1 raid.",
		goal = 1,
		reward = 150,
	},
	bank_ingredients = {
		id = "bank_ingredients",
		displayName = "Safe Keeper",
		description = "Bank 200 ingredients.",
		goal = 200,
		reward = 75,
	},
	equip_full = {
		id = "equip_full",
		displayName = "Full Course",
		description = "Equip a full creature with all slots filled.",
		goal = 1,
		reward = 100,
	},
	use_commands = {
		id = "use_commands",
		displayName = "Tactician",
		description = "Use 3 squad commands in raids.",
		goal = 3,
		reward = 75,
	},
}

return QuestDefinitions
