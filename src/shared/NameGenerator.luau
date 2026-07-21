--!strict
local Types = require(script.Parent.Types)

type PartDefinition = Types.PartDefinition
type CreatureBuild = Types.CreatureBuild

local NameGenerator = {}

local HEADLESS_ADJECTIVE = "Headless"
local LEGLESS_FALLBACK = "" -- no suffix when legs missing

function NameGenerator.generate(
	build: CreatureBuild,
	resolve: (uuid: string) -> PartDefinition?,
	seed: number?
): string
	local rng = Random.new(seed or math.floor(os.clock() * 1000))
	-- Suppress unused variable warning: rng is available for future fragment variation
	local _ = rng

	local headUuid = build.Slots["Head" :: Types.SlotName]
	local bodyUuid = build.Slots["Body" :: Types.SlotName]
	local legsUuid = build.Slots["Legs" :: Types.SlotName]
	local toppingUuid = build.Slots["Topping" :: Types.SlotName]

	local headDef: PartDefinition? = if headUuid then resolve(headUuid) else nil
	local bodyDef: PartDefinition? = if bodyUuid then resolve(bodyUuid) else nil
	local legsDef: PartDefinition? = if legsUuid then resolve(legsUuid) else nil
	local toppingDef: PartDefinition? = if toppingUuid then resolve(toppingUuid) else nil

	local parts: { string } = {}

	-- Topping prefix (optional)
	if toppingDef then
		table.insert(parts, toppingDef.nameFragment)
	end

	-- Head adjective or "Headless"
	if headDef then
		table.insert(parts, headDef.nameFragment)
	else
		table.insert(parts, HEADLESS_ADJECTIVE)
	end

	-- Body core noun
	if bodyDef then
		table.insert(parts, bodyDef.nameFragment)
	else
		table.insert(parts, "Thing")
	end

	-- Legs suffix (optional, omit if missing)
	if legsDef and legsDef.nameFragment ~= LEGLESS_FALLBACK then
		table.insert(parts, legsDef.nameFragment)
	end

	return table.concat(parts, " ")
end

return NameGenerator
