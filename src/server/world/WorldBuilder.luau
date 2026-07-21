--!strict
local Workspace = game:GetService("Workspace")

local WorldBuilder = {}

local NUM_PLOTS = 8
local RING_RADIUS = 140
local PLOT_SIZE = 24
local WALL_HEIGHT = 6
local WALL_THICKNESS = 1
local CANOPY_HEIGHT = 12
local BOT_ARENA_OFFSET = Vector3.new(300, 0, 300)
local PANTRY_MAX_HP = 600

local CANOPY_COLORS: { Color3 } = {
	Color3.fromRGB(255, 87, 87),
	Color3.fromRGB(255, 165, 50),
	Color3.fromRGB(255, 230, 50),
	Color3.fromRGB(80, 220, 100),
	Color3.fromRGB(50, 180, 255),
	Color3.fromRGB(130, 80, 255),
	Color3.fromRGB(240, 100, 200),
	Color3.fromRGB(200, 200, 200),
}

local deps: { [string]: any } = nil :: any
local foodCourt: Folder = nil :: any
local plotModels: { [string]: Model } = {}

local function makePart(props: {
	name: string?,
	size: Vector3?,
	position: Vector3?,
	color: Color3?,
	material: Enum.Material?,
	anchored: boolean?,
	canCollide: boolean?,
	transparency: number?,
	shape: Enum.PartType?,
	parent: Instance?,
}): Part
	local part = Instance.new("Part")
	part.Name = props.name or "Part"
	part.Size = props.size or Vector3.new(4, 1, 4)
	part.Position = props.position or Vector3.zero
	part.Color = props.color or Color3.fromRGB(200, 200, 200)
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.Anchored = if props.anchored ~= nil then props.anchored else true
	part.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	part.Transparency = props.transparency or 0
	if props.shape then
		part.Shape = props.shape
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.parent then
		part.Parent = props.parent
	end
	return part
end

local function buildCentralPlaza(parent: Instance): SpawnLocation
	local disc = makePart({
		name = "PlazaFloor",
		size = Vector3.new(60, 2, 60),
		position = Vector3.new(0, -0.5, 0),
		color = Color3.fromRGB(245, 220, 180),
		material = Enum.Material.Marble,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	})
	disc.Orientation = Vector3.new(0, 0, 90)

	makePart({
		name = "PlazaRing",
		size = Vector3.new(64, 1, 64),
		position = Vector3.new(0, -0.9, 0),
		color = Color3.fromRGB(180, 130, 80),
		material = Enum.Material.Brick,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	}).Orientation = Vector3.new(0, 0, 90)

	makePart({
		name = "FountainBase",
		size = Vector3.new(10, 3, 10),
		position = Vector3.new(0, 1, 0),
		color = Color3.fromRGB(160, 160, 170),
		material = Enum.Material.Concrete,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	}).Orientation = Vector3.new(0, 0, 90)

	makePart({
		name = "FountainPillar",
		size = Vector3.new(2, 6, 2),
		position = Vector3.new(0, 5, 0),
		color = Color3.fromRGB(180, 180, 190),
		material = Enum.Material.Concrete,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	})

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "MainSpawn"
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(0, 0.5, 20)
	spawn.Anchored = true
	spawn.Material = Enum.Material.Neon
	spawn.Color = Color3.fromRGB(255, 255, 200)
	spawn.Transparency = 0.5
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Parent = parent

	return spawn
end

local function buildPlot(index: number, center: Vector3, facingAngle: number, canopyColor: Color3, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Plot" .. tostring(index)

	local floor = makePart({
		name = "Floor",
		size = Vector3.new(PLOT_SIZE, 1, PLOT_SIZE),
		position = center + Vector3.new(0, 0, 0),
		color = Color3.fromRGB(220, 210, 200),
		material = Enum.Material.WoodPlanks,
		parent = model,
	})
	model.PrimaryPart = floor

	local halfSize = PLOT_SIZE / 2
	local wallPositions = {
		{ offset = Vector3.new(0, WALL_HEIGHT / 2, -halfSize), size = Vector3.new(PLOT_SIZE, WALL_HEIGHT, WALL_THICKNESS) },
		{ offset = Vector3.new(0, WALL_HEIGHT / 2, halfSize), size = Vector3.new(PLOT_SIZE, WALL_HEIGHT, WALL_THICKNESS) },
		{ offset = Vector3.new(-halfSize, WALL_HEIGHT / 2, 0), size = Vector3.new(WALL_THICKNESS, WALL_HEIGHT, PLOT_SIZE) },
		{ offset = Vector3.new(halfSize, WALL_HEIGHT / 2, 0), size = Vector3.new(WALL_THICKNESS, WALL_HEIGHT, PLOT_SIZE) },
	}

	for i, wallDef in wallPositions do
		makePart({
			name = "Wall" .. tostring(i),
			size = wallDef.size,
			position = center + wallDef.offset,
			color = Color3.fromRGB(240, 240, 235),
			material = Enum.Material.SmoothPlastic,
			transparency = 0.3,
			parent = model,
		})
	end

	makePart({
		name = "Canopy",
		size = Vector3.new(PLOT_SIZE + 2, 0.5, PLOT_SIZE + 2),
		position = center + Vector3.new(0, CANOPY_HEIGHT, 0),
		color = canopyColor,
		material = Enum.Material.Fabric,
		transparency = 0.2,
		parent = model,
	})

	local fridgePart = makePart({
		name = "Fridge",
		size = Vector3.new(4, 6, 3),
		position = center + Vector3.new(-8, 3, -8),
		color = Color3.fromRGB(230, 230, 240),
		material = Enum.Material.Metal,
		parent = model,
	})
	local fridgePrompt = Instance.new("ProximityPrompt")
	fridgePrompt.ObjectText = "Open Mystery Fridge"
	fridgePrompt.ActionText = "Roll"
	fridgePrompt.MaxActivationDistance = 8
	fridgePrompt.HoldDuration = 0
	fridgePrompt.Parent = fridgePart

	local pantry = makePart({
		name = "Pantry",
		size = Vector3.new(6, 4, 8),
		position = center + Vector3.new(8, 2, 0),
		color = Color3.fromRGB(180, 120, 60),
		material = Enum.Material.Wood,
		parent = model,
	})
	pantry:SetAttribute("MaxHp", PANTRY_MAX_HP)
	pantry:SetAttribute("Hp", PANTRY_MAX_HP)

	local bankChest = makePart({
		name = "BankChest",
		size = Vector3.new(3, 3, 4),
		position = center + Vector3.new(0, 1.5, -9),
		color = Color3.fromRGB(200, 170, 50),
		material = Enum.Material.Metal,
		parent = model,
	})
	local bankPrompt = Instance.new("ProximityPrompt")
	bankPrompt.ObjectText = "Bank Ingredients"
	bankPrompt.ActionText = "Bank"
	bankPrompt.MaxActivationDistance = 8
	bankPrompt.HoldDuration = 0
	bankPrompt.Parent = bankChest

	local productionCounter = makePart({
		name = "ProductionCounter",
		size = Vector3.new(6, 3, 3),
		position = center + Vector3.new(-8, 1.5, 6),
		color = Color3.fromRGB(100, 140, 180),
		material = Enum.Material.Granite,
		parent = model,
	})
	local prodPrompt = Instance.new("ProximityPrompt")
	prodPrompt.ObjectText = "Collect Production"
	prodPrompt.ActionText = "Collect"
	prodPrompt.MaxActivationDistance = 8
	prodPrompt.HoldDuration = 0
	prodPrompt.Parent = productionCounter

	local defenderSpawns = Instance.new("Folder")
	defenderSpawns.Name = "DefenderSpawns"
	defenderSpawns.Parent = model
	for d = 1, 3 do
		local angle = (d - 1) * (2 * math.pi / 3)
		local offset = Vector3.new(math.cos(angle) * 5, 0.5, math.sin(angle) * 5)
		makePart({
			name = "DefSpawn" .. tostring(d),
			size = Vector3.new(3, 0.2, 3),
			position = center + offset,
			transparency = 1,
			canCollide = false,
			parent = defenderSpawns,
		})
	end

	local attackerSpawns = Instance.new("Folder")
	attackerSpawns.Name = "AttackerSpawns"
	attackerSpawns.Parent = model
	local edgeOffset = halfSize + 4
	for a = 1, 3 do
		local spread = (a - 2) * 6
		local facingRad = math.rad(facingAngle)
		local edgePos = center + Vector3.new(
			math.cos(facingRad) * edgeOffset + math.sin(facingRad) * spread,
			0.5,
			math.sin(facingRad) * edgeOffset - math.cos(facingRad) * spread
		)
		makePart({
			name = "AtkSpawn" .. tostring(a),
			size = Vector3.new(3, 0.2, 3),
			position = edgePos,
			transparency = 1,
			canCollide = false,
			parent = attackerSpawns,
		})
	end

	local viewPad = makePart({
		name = "ViewPad",
		size = Vector3.new(4, 0.2, 4),
		position = center + Vector3.new(math.cos(math.rad(facingAngle)) * (halfSize + 8), 0.5, math.sin(math.rad(facingAngle)) * (halfSize + 8)),
		transparency = 1,
		canCollide = false,
		parent = model,
	})

	local ownerSign = makePart({
		name = "OwnerSign",
		size = Vector3.new(8, 4, 0.5),
		position = center + Vector3.new(0, 8, halfSize + 1),
		color = Color3.fromRGB(60, 60, 60),
		material = Enum.Material.SmoothPlastic,
		parent = model,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.Parent = ownerSign
	local label = Instance.new("TextLabel")
	label.Name = "OwnerLabel"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "Available"
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui

	model.Parent = parent
	return model
end

local function wirePrompt(part: Instance, callback: (player: Player) -> ())
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		(prompt :: ProximityPrompt).Triggered:Connect(callback)
	end
end

function WorldBuilder.init(initDeps: { [string]: any })
	deps = initDeps
end

function WorldBuilder.start()
end

function WorldBuilder.build()
	local court = Instance.new("Folder")
	court.Name = "FoodCourt"
	court.Parent = Workspace
	foodCourt = court

	buildCentralPlaza(court)

	for i = 1, NUM_PLOTS do
		local angle = (i - 1) * (360 / NUM_PLOTS)
		local rad = math.rad(angle)
		local center = Vector3.new(math.cos(rad) * RING_RADIUS, 0, math.sin(rad) * RING_RADIUS)
		local facingAngle = angle + 180
		local canopyColor = CANOPY_COLORS[i]
		local plotModel = buildPlot(i, center, facingAngle, canopyColor, court)
		plotModels["Plot" .. tostring(i)] = plotModel
	end

	local botCenter = BOT_ARENA_OFFSET
	local botPlot = buildPlot(9, botCenter, 0, Color3.fromRGB(80, 80, 80), court)
	botPlot.Name = "BotArena"
	plotModels["BotArena"] = botPlot

	WorldBuilder.wirePrompts()
end

function WorldBuilder.wirePrompts()
	for plotId, model in plotModels do
		local fridge = model:FindFirstChild("Fridge")
		if fridge then
			wirePrompt(fridge, function(player: Player)
				if deps.RngService and deps.RngService.doRoll then
					deps.RngService.doRoll(player)
				end
			end)
		end

		local bankChest = model:FindFirstChild("BankChest")
		if bankChest then
			wirePrompt(bankChest, function(player: Player)
				if deps.EconomyService and deps.EconomyService.bankIngredients then
					deps.EconomyService.bankIngredients(player)
				end
			end)
		end

		local productionCounter = model:FindFirstChild("ProductionCounter")
		if productionCounter then
			wirePrompt(productionCounter, function(player: Player)
				if deps.EconomyService and deps.EconomyService.collectProduction then
					deps.EconomyService.collectProduction(player)
				end
			end)
		end
	end
end

function WorldBuilder.getPlotModel(plotId: string): Model?
	return plotModels[plotId]
end

function WorldBuilder.getFoodCourt(): Folder
	return foodCourt
end

return WorldBuilder
