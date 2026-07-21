--!strict
local Types = require(script.Parent.Types)

type PartDefinition = Types.PartDefinition
type VisualSpec = Types.VisualSpec
type SlotName = Types.SlotName
type RarityId = Types.RarityId

local BuildVisuals = {}

local RARITY_COLORS: { [number]: Color3 } = {
	[1] = Color3.fromRGB(180, 180, 180),
	[2] = Color3.fromRGB(0, 180, 0),
	[3] = Color3.fromRGB(0, 120, 255),
	[4] = Color3.fromRGB(160, 0, 255),
	[5] = Color3.fromRGB(255, 200, 0),
	[6] = Color3.fromRGB(255, 50, 20),
}

local SLOT_TO_MOUNT: { [string]: string } = {
	Head = "HeadMount",
	Body = "BodyMount",
	Arms = "LeftArmMount",
	Legs = "LegsMount",
	Topping = "ToppingMount",
}

local SHAPE_MAP: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
	Wedge = Enum.PartType.Wedge,
}

function BuildVisuals.buildPart(def: PartDefinition, rarity: RarityId): Model
	local model = Instance.new("Model")
	model.Name = def.id

	local rarityColor = RARITY_COLORS[rarity] or RARITY_COLORS[1]
	local accentApplied = false

	for i, spec in def.visual do
		local part: Part

		if spec.shape == "Wedge" then
			local wedge = Instance.new("WedgePart")
			wedge.Size = spec.size
			part = wedge :: any
		else
			part = Instance.new("Part")
			;(part :: Part).Shape = SHAPE_MAP[spec.shape] or Enum.PartType.Block
			part.Size = spec.size
		end

		part.CFrame = spec.offset
		part.Anchored = true
		part.CanCollide = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth

		if not accentApplied and i == #def.visual then
			part.Color = rarityColor
			accentApplied = true
		else
			part.Color = spec.color
		end

		if spec.material then
			part.Material = spec.material
		end

		part.Name = def.id .. "_p" .. tostring(i)
		part.Parent = model
	end

	if not accentApplied and #def.visual > 0 then
		local firstChild = model:FindFirstChildWhichIsA("BasePart")
		if firstChild then
			(firstChild :: BasePart).Color = rarityColor
		end
	end

	return model
end

function BuildVisuals.attachTo(rig: Model, slot: SlotName, partModel: Model): ()
	local mountName = SLOT_TO_MOUNT[slot]
	if not mountName then
		return
	end

	local mount = rig:FindFirstChild(mountName, true)
	if not mount or not mount:IsA("BasePart") then
		return
	end

	local mountCFrame = mount.CFrame

	for _, child in partModel:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = false
			child.CanCollide = false
			child.CFrame = mountCFrame * child.CFrame

			local weld = Instance.new("WeldConstraint")
			weld.Part0 = mount
			weld.Part1 = child
			weld.Parent = child

			child.Parent = rig
		end
	end

	partModel:Destroy()
end

function BuildVisuals.buildRig(): Model
	local model = Instance.new("Model")
	model.Name = "CreatureRig"

	local rootPart = Instance.new("Part")
	rootPart.Name = "HumanoidRootPart"
	rootPart.Size = Vector3.new(2, 2, 1)
	rootPart.Transparency = 1
	rootPart.Anchored = false
	rootPart.CanCollide = false
	rootPart.TopSurface = Enum.SurfaceType.Smooth
	rootPart.BottomSurface = Enum.SurfaceType.Smooth
	rootPart.Parent = model

	model.PrimaryPart = rootPart

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2, 2.5, 1.2)
	torso.Anchored = false
	torso.CanCollide = false
	torso.Color = Color3.fromRGB(140, 140, 140)
	torso.TopSurface = Enum.SurfaceType.Smooth
	torso.BottomSurface = Enum.SurfaceType.Smooth
	torso.CFrame = rootPart.CFrame
	torso.Parent = model

	local rootWeld = Instance.new("WeldConstraint")
	rootWeld.Part0 = rootPart
	rootWeld.Part1 = torso
	rootWeld.Parent = torso

	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model

	local mountOffsets: { { name: string, offset: CFrame } } = {
		{ name = "HeadMount", offset = CFrame.new(0, 1.5, 0) },
		{ name = "BodyMount", offset = CFrame.new(0, 0, 0) },
		{ name = "LeftArmMount", offset = CFrame.new(-1.2, 0.3, 0) },
		{ name = "RightArmMount", offset = CFrame.new(1.2, 0.3, 0) },
		{ name = "LegsMount", offset = CFrame.new(0, -1.5, 0) },
		{ name = "ToppingMount", offset = CFrame.new(0, 2.5, 0) },
	}

	for _, mountInfo in mountOffsets do
		local mountPart = Instance.new("Part")
		mountPart.Name = mountInfo.name
		mountPart.Size = Vector3.new(0.2, 0.2, 0.2)
		mountPart.Transparency = 1
		mountPart.Anchored = false
		mountPart.CanCollide = false
		mountPart.CFrame = torso.CFrame * mountInfo.offset
		mountPart.Parent = model

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = torso
		weld.Part1 = mountPart
		weld.Parent = mountPart
	end

	return model
end

return BuildVisuals
