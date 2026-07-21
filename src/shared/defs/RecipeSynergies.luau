--!strict
local Types = require(script.Parent.Parent.Types)

type SynergyRule = Types.SynergyRule

local RecipeSynergies: { SynergyRule } = {
	{
		id = "inferno_aura",
		displayName = "Inferno Aura",
		description = "3 Spicy parts unleash a fiery aura that boosts attack by 20%.",
		requires = { traitId = "spicy", count = 3 },
		grants = { statMult = { atk = 1.2 }, ability = "Inferno Aura" },
	},
	{
		id = "brain_freeze",
		displayName = "Brain Freeze",
		description = "3 Frozen parts chill enemies, granting a 30% defensive speed advantage.",
		requires = { traitId = "frozen", count = 3 },
		grants = { statMult = { spd = 0.7 }, ability = "Brain Freeze" },
	},
	{
		id = "glue_trap",
		displayName = "Glue Trap",
		description = "3 Sticky parts form a glue trap, boosting HP by 30%.",
		requires = { traitId = "sticky", count = 3 },
		grants = { statMult = { hp = 1.3 }, ability = "Glue Trap" },
	},
	{
		id = "sugar_rush",
		displayName = "Sugar Rush",
		description = "3 Sweet parts trigger a sugar rush, boosting speed by 25%.",
		requires = { traitId = "sweet", count = 3 },
		grants = { statMult = { spd = 1.25 }, ability = "Sugar Rush" },
	},
	{
		id = "slippery_strike",
		displayName = "Slippery Strike",
		description = "3 Greasy parts enable slippery strikes: +15% atk, +10% speed.",
		requires = { traitId = "greasy", count = 3 },
		grants = { statMult = { atk = 1.15, spd = 1.1 }, ability = "Slippery Strike" },
	},
	{
		id = "iron_stomach",
		displayName = "Iron Stomach",
		description = "3 Stale parts harden the body, boosting HP by 40%.",
		requires = { traitId = "stale", count = 3 },
		grants = { statMult = { hp = 1.4 }, ability = "Iron Stomach" },
	},
}

return RecipeSynergies
