--!strict
local Types = {}

export type SlotName = "Head" | "Body" | "Arms" | "Legs" | "Topping"
export type RarityId = number

export type PartInstance = { uuid: string, d: string, r: RarityId, t: string?, o: number }

export type PartDefinition = {
	id: string,
	slot: SlotName,
	displayName: string,
	nameFragment: string,
	baseStats: { hp: number, atk: number, spd: number },
	traitPool: { string },
	visual: VisualSpec,
}

export type VisualSpec = {
	{
		shape: "Block" | "Ball" | "Cylinder" | "Wedge",
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?,
	}
}

export type TraitDefinition = {
	id: string,
	displayName: string,
	description: string,
	status: {
		kind: "burn" | "slow" | "weaken" | "heal" | "shieldSelf" | "haste",
		magnitude: number,
		duration: number,
		chance: number,
	},
}

export type SynergyRule = {
	id: string,
	displayName: string,
	description: string,
	requires: { traitId: string, count: number },
	grants: { statMult: { hp: number?, atk: number?, spd: number? }?, ability: string? },
}

export type CreatureBuild = { Slots: { [SlotName]: string? } }
export type CreatureStats = { hp: number, atk: number, spd: number, abilities: { string }, power: number }

export type RaidPhase = "Idle" | "Scouting" | "Deploying" | "Active" | "Resolved"
export type RaidClientState = {
	phase: RaidPhase,
	targetPlotId: string?,
	isBot: boolean?,
	endsAt: number?,
	attackers: { CombatantSnapshot }?,
	defenders: { CombatantSnapshot }?,
	commands: { [string]: number }?,
}
export type CombatantSnapshot = {
	id: string,
	name: string,
	hp: number,
	maxHp: number,
	team: "attack" | "defend",
}

export type CombatEvent =
	{ kind: "damage", targetId: string, amount: number, crit: boolean }
	| { kind: "death", targetId: string }
	| { kind: "status", targetId: string, statusKind: string, duration: number }
	| { kind: "objective", objectiveId: string, hp: number, maxHp: number }

return Types
