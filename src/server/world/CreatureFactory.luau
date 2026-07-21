--!strict
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildVisuals = require(Shared:WaitForChild("BuildVisuals"))
local BodyPartDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("BodyPartDefinitions"))

local CREATURE_TAG = "FFCreature"
local WALK_SPEED_MIN = 8
local WALK_SPEED_MAX = 26
local WALK_SPEED_SPD_DIVISOR = 8
local BILLBOARD_SIZE = UDim2.new(0, 200, 0, 50)
local BILLBOARD_OFFSET = Vector3.new(0, 3, 0)

local TEAM_COLORS: { [string]: Color3 } = {
	attack = Color3.fromRGB(80, 200, 80),
	defend = Color3.fromRGB(220, 50, 50),
}

local CreatureFactory = {}

local function createBillboard(model: Model, name: string, team: string)
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	if not head then
		return
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "CreatureBillboard"
	billboard.Size = BILLBOARD_SIZE
	billboard.StudsOffset = BILLBOARD_OFFSET
	billboard.AlwaysOnTop = true
	billboard.Adornee = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
	nameLabel.Position = UDim2.new(0, 0, 0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = name
	nameLabel.TextColor3 = TEAM_COLORS[team] or Color3.new(1, 1, 1)
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.Parent = billboard

	local barBackground = Instance.new("Frame")
	barBackground.Name = "HealthBarBg"
	barBackground.Size = UDim2.new(0.8, 0, 0.2, 0)
	barBackground.Position = UDim2.new(0.1, 0, 0.55, 0)
	barBackground.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	barBackground.BorderSizePixel = 0

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = barBackground

	local barFill = Instance.new("Frame")
	barFill.Name = "HealthBarFill"
	barFill.Size = UDim2.new(1, 0, 1, 0)
	barFill.BackgroundColor3 = TEAM_COLORS[team] or Color3.fromRGB(80, 200, 80)
	barFill.BorderSizePixel = 0

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.5, 0)
	fillCorner.Parent = barFill

	barFill.Parent = barBackground
	barBackground.Parent = billboard
	billboard.Parent = head
end

function CreatureFactory.spawnCreature(
	snapshot: { build: any, stats: any, name: string },
	cframe: CFrame,
	team: string
): Model
	local rig = BuildVisuals.buildRig()

	local slots = (snapshot.build :: any).Slots :: { [string]: any }
	for slotName, slotData in slots do
		if slotData then
			local defId: string = slotData.defId
			local rarity: number = slotData.rarity
			local def = (BodyPartDefinitions :: any)[defId]
			if def then
				local partModel = BuildVisuals.buildPart(def, rarity)
				BuildVisuals.attachTo(rig, slotName :: any, partModel)
			end
		end
	end

	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		humanoid = Instance.new("Humanoid")
		humanoid.Parent = rig
	end

	local stats = snapshot.stats :: any
	humanoid.MaxHealth = stats.hp
	humanoid.Health = stats.hp
	humanoid.WalkSpeed = math.clamp(
		WALK_SPEED_MIN + stats.spd / WALK_SPEED_SPD_DIVISOR,
		WALK_SPEED_MIN,
		WALK_SPEED_MAX
	)

	rig.Name = snapshot.name

	createBillboard(rig, snapshot.name, team)

	CollectionService:AddTag(rig, CREATURE_TAG)

	rig:SetAttribute("CombatantId", HttpService:GenerateGUID(false))
	rig:SetAttribute("Team", team)
	rig:SetAttribute("Atk", stats.atk)
	rig:SetAttribute("Spd", stats.spd)

	if rig.PrimaryPart then
		rig:PivotTo(cframe)
	end
	rig.Parent = workspace

	return rig
end

function CreatureFactory.despawn(model: Model)
	CollectionService:RemoveTag(model, CREATURE_TAG)
	model:Destroy()
end

function CreatureFactory.init(_deps: { [string]: any })
end

function CreatureFactory.start()
end

return CreatureFactory
