--!strict
local Types = require(script.Parent.Parent.Types)

type TraitDefinition = Types.TraitDefinition

local TraitDefinitions: { [string]: TraitDefinition } = {
	spicy = {
		id = "spicy",
		displayName = "Spicy",
		description = "Burns the target for 3% max HP/s over 3s.",
		status = { kind = "burn", magnitude = 0.03, duration = 3, chance = 0.30 },
	},
	frozen = {
		id = "frozen",
		displayName = "Frozen",
		description = "Slows the target by 30% speed for 2.5s.",
		status = { kind = "slow", magnitude = 0.30, duration = 2.5, chance = 0.30 },
	},
	sticky = {
		id = "sticky",
		displayName = "Sticky",
		description = "Weakens the target's attack by 20% for 3s.",
		status = { kind = "weaken", magnitude = 0.20, duration = 3, chance = 0.25 },
	},
	sweet = {
		id = "sweet",
		displayName = "Sweet",
		description = "Heals self for 2% max HP on hit.",
		status = { kind = "heal", magnitude = 0.02, duration = 0, chance = 1.00 },
	},
	greasy = {
		id = "greasy",
		displayName = "Greasy",
		description = "Grants +15% speed for 2s on hit.",
		status = { kind = "haste", magnitude = 0.15, duration = 2, chance = 0.25 },
	},
	stale = {
		id = "stale",
		displayName = "Stale",
		description = "Shields self, absorbing the next hit. Cooldown 8s.",
		status = { kind = "shieldSelf", magnitude = 1, duration = 8, chance = 1.00 },
	},
}

return TraitDefinitions
