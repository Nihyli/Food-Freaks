--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local BuildVisuals = require(Shared:WaitForChild("BuildVisuals"))
local BodyPartDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("BodyPartDefinitions"))
local SynergyCore = require(Shared:WaitForChild("SynergyCore"))

local BuilderController = {}

local ORANGE = Color3.fromRGB(255, 140, 50)
local RED = Color3.fromRGB(220, 50, 50)
local CREAM = Color3.fromRGB(255, 245, 230)
local DARK = Color3.fromRGB(60, 40, 20)
local GREEN = Color3.fromRGB(80, 200, 80)
local SLOT_EMPTY = Color3.fromRGB(120, 110, 100)
local FONT = Enum.Font.GothamBold
local CORNER = UDim.new(0, 10)

local deps: { [string]: any } = {}
local selectedCreatureIdx = 1
local selectedSlot = "Head"
local creatures: { any } = {}
local inventory: { any } = {}

local panel: Frame = nil :: any
local tabButtons: { TextButton } = {}
local slotButtons: { [string]: TextButton } = {}
local viewport: ViewportFrame = nil :: any
local viewportCamera: Camera = nil :: any
local inventoryScroll: ScrollingFrame = nil :: any
local statsLabel: TextLabel = nil :: any
local synergyLabel: TextLabel = nil :: any
local warningLabel: TextLabel = nil :: any
local confirmDialog: Frame = nil :: any
local currentRig: Model? = nil
local pendingDiscardUuid: string? = nil

local function addCorner(parent: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = CORNER
	c.Parent = parent
end

local function addSizeConstraint(parent: TextLabel, max: number)
	local sc = Instance.new("UITextSizeConstraint")
	sc.MinTextSize = 12
	sc.MaxTextSize = max
	sc.Parent = parent
end

local function clearChildren(parent: Instance)
	for _, child in parent:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function getCreature(): any?
	return creatures[selectedCreatureIdx]
end

local function resolvePartFromInventory(uuid: string): (any?, number?, string?)
	for _, part in inventory do
		if part.uuid == uuid then
			local def = BodyPartDefinitions[part.d]
			return def, part.r, part.t
		end
	end
	return nil, nil, nil
end

local function findPartInInventory(uuid: string): any?
	for _, part in inventory do
		if part.uuid == uuid then
			return part
		end
	end
	return nil
end

local function refreshPreview()
	if currentRig then
		currentRig:Destroy()
		currentRig = nil
	end
	local creature = getCreature()
	if not creature then
		return
	end

	local ok, rig = pcall(BuildVisuals.buildRig)
	if not ok or not rig then
		return
	end
	currentRig = rig

	local slots = creature.Slots or {}
	for _, slotName in Constants.SLOT_NAMES do
		local uuid = slots[slotName]
		if uuid then
			local def, rarity = resolvePartFromInventory(uuid)
			if def then
				local partOk, partModel = pcall(BuildVisuals.buildPart, def, rarity or 1)
				if partOk and partModel then
					pcall(BuildVisuals.attachTo, rig, slotName, partModel)
				end
			end
		end
	end

	rig.Parent = viewport
end

local function refreshSlotButtons()
	local creature = getCreature()
	local slots = if creature then (creature.Slots or {}) else {}

	for slotName, btn in slotButtons do
		local uuid = slots[slotName]
		if uuid then
			local part = findPartInInventory(uuid)
			if part then
				btn.BackgroundColor3 = Constants.RARITY_COLORS[part.r] or SLOT_EMPTY
				btn.Text = slotName .. "\n" .. (Constants.RARITY_NAMES[part.r] or "?")
			else
				btn.BackgroundColor3 = SLOT_EMPTY
				btn.Text = slotName
			end
		else
			btn.BackgroundColor3 = SLOT_EMPTY
			btn.Text = slotName
		end
		btn.BorderColor3 = if slotName == selectedSlot then ORANGE else DARK
		btn.BorderSizePixel = if slotName == selectedSlot then 3 else 0
	end
end

local function refreshStats()
	local creature = getCreature()
	if not creature then
		statsLabel.Text = "No creature"
		synergyLabel.Text = ""
		return
	end

	local ok, stats = pcall(SynergyCore.computeStats, creature, resolvePartFromInventory)
	if ok and stats then
		statsLabel.Text = string.format("HP: %d  ATK: %d  SPD: %d  Power: %d", stats.hp, stats.atk, stats.spd, stats.power)
		if #stats.abilities > 0 then
			synergyLabel.Text = table.concat(stats.abilities, ", ")
		else
			synergyLabel.Text = ""
		end
	else
		statsLabel.Text = "HP: 0  ATK: 0  SPD: 0"
		synergyLabel.Text = ""
	end

	-- Incomplete warning
	local slots = creature.Slots or {}
	local filled = 0
	for _, slotName in Constants.SLOT_NAMES do
		if slots[slotName] then
			filled += 1
		end
	end
	warningLabel.Visible = filled < #Constants.SLOT_NAMES
end

local function refreshInventoryList()
	clearChildren(inventoryScroll)

	local filtered: { any } = {}
	for _, part in inventory do
		local def = BodyPartDefinitions[part.d]
		if def and def.slot == selectedSlot then
			table.insert(filtered, part)
		end
	end

	table.sort(filtered, function(a, b)
		return (a.r or 0) > (b.r or 0)
	end)

	for i, part in filtered do
		local def = BodyPartDefinitions[part.d]
		if not def then
			continue
		end

		local row = Instance.new("Frame")
		row.Name = "Part_" .. tostring(i)
		row.Size = UDim2.new(1, 0, 0, 52)
		row.BackgroundColor3 = Color3.fromRGB(245, 238, 225)
		row.BorderSizePixel = 0
		row.LayoutOrder = i
		row.Parent = inventoryScroll
		addCorner(row)

		-- Rarity color bar
		local rarityBar = Instance.new("Frame")
		rarityBar.Size = UDim2.new(0, 6, 0.8, 0)
		rarityBar.Position = UDim2.new(0, 4, 0.1, 0)
		rarityBar.BackgroundColor3 = Constants.RARITY_COLORS[part.r] or SLOT_EMPTY
		rarityBar.BorderSizePixel = 0
		rarityBar.Parent = row

		-- Name
		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.35, -14, 0.5, 0)
		nameLbl.Position = UDim2.new(0, 14, 0, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = FONT
		nameLbl.TextScaled = true
		nameLbl.TextColor3 = DARK
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Text = def.displayName
		nameLbl.Parent = row
		addSizeConstraint(nameLbl, 14)

		-- Stats
		local statLbl = Instance.new("TextLabel")
		statLbl.Size = UDim2.new(0.35, -14, 0.5, 0)
		statLbl.Position = UDim2.new(0, 14, 0.5, 0)
		statLbl.BackgroundTransparency = 1
		statLbl.Font = FONT
		statLbl.TextScaled = true
		statLbl.TextColor3 = Color3.fromRGB(100, 90, 70)
		statLbl.TextXAlignment = Enum.TextXAlignment.Left
		statLbl.Text = string.format("HP:%d ATK:%d SPD:%d", def.baseStats.hp, def.baseStats.atk, def.baseStats.spd)
		statLbl.Parent = row
		addSizeConstraint(statLbl, 12)

		-- Trait chip
		if part.t then
			local traitChip = Instance.new("TextLabel")
			traitChip.Size = UDim2.new(0.15, 0, 0.5, -4)
			traitChip.Position = UDim2.new(0.35, 0, 0.25, 0)
			traitChip.AnchorPoint = Vector2.new(0, 0.5)
			traitChip.BackgroundColor3 = ORANGE
			traitChip.Font = FONT
			traitChip.TextScaled = true
			traitChip.TextColor3 = Color3.new(1, 1, 1)
			traitChip.Text = tostring(part.t)
			traitChip.Parent = row
			addCorner(traitChip)
			addSizeConstraint(traitChip, 12)
		end

		-- Equip button
		local equipBtn = Instance.new("TextButton")
		equipBtn.Size = UDim2.new(0.2, -4, 0.7, 0)
		equipBtn.Position = UDim2.new(0.55, 0, 0.15, 0)
		equipBtn.BackgroundColor3 = GREEN
		equipBtn.Font = FONT
		equipBtn.TextScaled = true
		equipBtn.TextColor3 = Color3.new(1, 1, 1)
		equipBtn.Text = "Equip"
		equipBtn.BorderSizePixel = 0
		equipBtn.Parent = row
		addCorner(equipBtn)
		addSizeConstraint(equipBtn, 14)
		equipBtn.Activated:Connect(function()
			deps.Net.fire(Constants.Remotes.EquipPart, selectedCreatureIdx, part.uuid, selectedSlot)
		end)

		-- Discard button
		local discardBtn = Instance.new("TextButton")
		discardBtn.Size = UDim2.new(0.2, -4, 0.7, 0)
		discardBtn.Position = UDim2.new(0.78, 0, 0.15, 0)
		discardBtn.BackgroundColor3 = RED
		discardBtn.Font = FONT
		discardBtn.TextScaled = true
		discardBtn.TextColor3 = Color3.new(1, 1, 1)
		discardBtn.Text = "Discard"
		discardBtn.BorderSizePixel = 0
		discardBtn.Parent = row
		addCorner(discardBtn)
		addSizeConstraint(discardBtn, 14)
		discardBtn.Activated:Connect(function()
			pendingDiscardUuid = part.uuid
			confirmDialog.Visible = true
		end)
	end

	inventoryScroll.CanvasSize = UDim2.new(0, 0, 0, #filtered * 56)
end

local function refreshAll()
	refreshPreview()
	refreshSlotButtons()
	refreshStats()
	refreshInventoryList()
end

function BuilderController.init(initDeps: { [string]: any })
	deps = initDeps
	local panelLayer = deps.UIController.getLayer("PanelLayer")
	local overlayLayer = deps.UIController.getLayer("OverlayLayer")

	-- Main panel
	panel = Instance.new("Frame")
	panel.Name = "BuilderPanel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = CREAM
	panel.BorderSizePixel = 0
	panel.Parent = panelLayer
	addCorner(panel)
	deps.UIController.registerPanel("builder", panel)

	-- Close button
	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 44, 0, 44)
	closeBtn.Position = UDim2.new(1, -50, 0, 6)
	closeBtn.BackgroundColor3 = RED
	closeBtn.Font = FONT
	closeBtn.TextScaled = true
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Text = "X"
	closeBtn.BorderSizePixel = 0
	closeBtn.Parent = panel
	addCorner(closeBtn)
	closeBtn.Activated:Connect(function()
		deps.UIController.close()
	end)

	-- Creature tabs
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(0.5, 0, 0, 40)
	tabBar.Position = UDim2.new(0.02, 0, 0, 6)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = panel

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabBar

	for i = 1, 3 do
		local tab = Instance.new("TextButton")
		tab.Size = UDim2.new(0, 90, 1, 0)
		tab.BackgroundColor3 = if i == 1 then ORANGE else Color3.fromRGB(200, 190, 175)
		tab.Font = FONT
		tab.TextScaled = true
		tab.TextColor3 = Color3.new(1, 1, 1)
		tab.Text = "Creature " .. tostring(i)
		tab.BorderSizePixel = 0
		tab.LayoutOrder = i
		tab.Parent = tabBar
		addCorner(tab)
		local sc = Instance.new("UITextSizeConstraint")
		sc.MinTextSize = 12
		sc.MaxTextSize = 16
		sc.Parent = tab
		tabButtons[i] = tab
		tab.Activated:Connect(function()
			selectedCreatureIdx = i
			for j, tb in tabButtons do
				tb.BackgroundColor3 = if j == i then ORANGE else Color3.fromRGB(200, 190, 175)
			end
			refreshAll()
		end)
	end

	-- Viewport preview (left side)
	viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.new(0.48, 0, 0.55, 0)
	viewport.Position = UDim2.new(0.02, 0, 0, 50)
	viewport.BackgroundColor3 = Color3.fromRGB(50, 45, 60)
	viewport.BorderSizePixel = 0
	viewport.Parent = panel
	addCorner(viewport)

	viewportCamera = Instance.new("Camera")
	viewportCamera.CFrame = CFrame.new(Vector3.new(0, 3, 6), Vector3.new(0, 2, 0))
	viewportCamera.Parent = viewport
	viewport.CurrentCamera = viewportCamera

	-- Dice rename button
	local diceBtn = Instance.new("TextButton")
	diceBtn.Size = UDim2.new(0, 44, 0, 44)
	diceBtn.Position = UDim2.new(0.42, 0, 0, 55)
	diceBtn.BackgroundColor3 = ORANGE
	diceBtn.Font = FONT
	diceBtn.TextScaled = true
	diceBtn.TextColor3 = Color3.new(1, 1, 1)
	diceBtn.Text = "🎲"
	diceBtn.BorderSizePixel = 0
	diceBtn.Parent = panel
	addCorner(diceBtn)
	diceBtn.Activated:Connect(function()
		deps.Net.fire(Constants.Remotes.RenameCreature, selectedCreatureIdx)
	end)

	-- Slot buttons row (below viewport)
	local slotBar = Instance.new("Frame")
	slotBar.Size = UDim2.new(0.48, 0, 0, 44)
	slotBar.Position = UDim2.new(0.02, 0, 0.55, 55)
	slotBar.BackgroundTransparency = 1
	slotBar.Parent = panel

	local slotLayout = Instance.new("UIListLayout")
	slotLayout.FillDirection = Enum.FillDirection.Horizontal
	slotLayout.Padding = UDim.new(0, 4)
	slotLayout.Parent = slotBar

	for _, slotName in Constants.SLOT_NAMES do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0, 54, 1, 0)
		btn.BackgroundColor3 = SLOT_EMPTY
		btn.Font = FONT
		btn.TextScaled = true
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Text = slotName
		btn.BorderSizePixel = 0
		btn.Parent = slotBar
		addCorner(btn)
		local sc = Instance.new("UITextSizeConstraint")
		sc.MinTextSize = 10
		sc.MaxTextSize = 13
		sc.Parent = btn
		slotButtons[slotName] = btn
		btn.Activated:Connect(function()
			selectedSlot = slotName
			refreshSlotButtons()
			refreshInventoryList()
		end)
	end

	-- Inventory scroll (right side)
	inventoryScroll = Instance.new("ScrollingFrame")
	inventoryScroll.Size = UDim2.new(0.46, 0, 0.7, 0)
	inventoryScroll.Position = UDim2.new(0.52, 0, 0, 50)
	inventoryScroll.BackgroundColor3 = Color3.fromRGB(235, 225, 210)
	inventoryScroll.BorderSizePixel = 0
	inventoryScroll.ScrollBarThickness = 6
	inventoryScroll.Parent = panel
	addCorner(inventoryScroll)

	local invLayout = Instance.new("UIListLayout")
	invLayout.Padding = UDim.new(0, 4)
	invLayout.SortOrder = Enum.SortOrder.LayoutOrder
	invLayout.Parent = inventoryScroll

	local invPad = Instance.new("UIPadding")
	invPad.PaddingLeft = UDim.new(0, 4)
	invPad.PaddingRight = UDim.new(0, 4)
	invPad.PaddingTop = UDim.new(0, 4)
	invPad.Parent = inventoryScroll

	-- Stats footer
	local statsFooter = Instance.new("Frame")
	statsFooter.Size = UDim2.new(0.96, 0, 0, 50)
	statsFooter.Position = UDim2.new(0.02, 0, 1, -56)
	statsFooter.BackgroundColor3 = Color3.fromRGB(240, 230, 215)
	statsFooter.BorderSizePixel = 0
	statsFooter.Parent = panel
	addCorner(statsFooter)

	statsLabel = Instance.new("TextLabel")
	statsLabel.Size = UDim2.new(1, -10, 0.5, 0)
	statsLabel.Position = UDim2.new(0, 5, 0, 0)
	statsLabel.BackgroundTransparency = 1
	statsLabel.Font = FONT
	statsLabel.TextScaled = true
	statsLabel.TextColor3 = DARK
	statsLabel.Text = "HP: 0  ATK: 0  SPD: 0  Power: 0"
	statsLabel.Parent = statsFooter
	addSizeConstraint(statsLabel, 16)

	synergyLabel = Instance.new("TextLabel")
	synergyLabel.Size = UDim2.new(1, -10, 0.5, 0)
	synergyLabel.Position = UDim2.new(0, 5, 0.5, 0)
	synergyLabel.BackgroundTransparency = 1
	synergyLabel.Font = FONT
	synergyLabel.TextScaled = true
	synergyLabel.TextColor3 = ORANGE
	synergyLabel.Text = ""
	synergyLabel.Parent = statsFooter
	addSizeConstraint(synergyLabel, 14)

	-- Incomplete creature warning
	warningLabel = Instance.new("TextLabel")
	warningLabel.Size = UDim2.new(0.48, 0, 0, 20)
	warningLabel.Position = UDim2.new(0.02, 0, 0.55, 103)
	warningLabel.BackgroundTransparency = 1
	warningLabel.Font = FONT
	warningLabel.TextScaled = true
	warningLabel.TextColor3 = RED
	warningLabel.Text = "Creature incomplete — fill all slots!"
	warningLabel.Visible = false
	warningLabel.Parent = panel
	addSizeConstraint(warningLabel, 14)

	-- Confirmation dialog (overlay)
	confirmDialog = Instance.new("Frame")
	confirmDialog.Name = "ConfirmDialog"
	confirmDialog.Size = UDim2.new(0.5, 0, 0, 120)
	confirmDialog.Position = UDim2.fromScale(0.5, 0.5)
	confirmDialog.AnchorPoint = Vector2.new(0.5, 0.5)
	confirmDialog.BackgroundColor3 = CREAM
	confirmDialog.BorderSizePixel = 0
	confirmDialog.Visible = false
	confirmDialog.ZIndex = 5
	confirmDialog.Parent = overlayLayer
	addCorner(confirmDialog)

	local confirmLabel = Instance.new("TextLabel")
	confirmLabel.Size = UDim2.new(0.9, 0, 0.4, 0)
	confirmLabel.Position = UDim2.new(0.05, 0, 0.05, 0)
	confirmLabel.BackgroundTransparency = 1
	confirmLabel.Font = FONT
	confirmLabel.TextScaled = true
	confirmLabel.TextColor3 = DARK
	confirmLabel.Text = "Discard this part?"
	confirmLabel.Parent = confirmDialog
	addSizeConstraint(confirmLabel, 20)

	local yesBtn = Instance.new("TextButton")
	yesBtn.Name = "Yes"
	yesBtn.Size = UDim2.new(0.4, 0, 0.35, 0)
	yesBtn.Position = UDim2.new(0.05, 0, 0.55, 0)
	yesBtn.BackgroundColor3 = RED
	yesBtn.Font = FONT
	yesBtn.TextScaled = true
	yesBtn.TextColor3 = Color3.new(1, 1, 1)
	yesBtn.Text = "Yes, Discard"
	yesBtn.BorderSizePixel = 0
	yesBtn.Parent = confirmDialog
	addCorner(yesBtn)
	yesBtn.Activated:Connect(function()
		if pendingDiscardUuid then
			deps.Net.fire(Constants.Remotes.DiscardPart, pendingDiscardUuid)
			pendingDiscardUuid = nil
		end
		confirmDialog.Visible = false
	end)

	local noBtn = Instance.new("TextButton")
	noBtn.Size = UDim2.new(0.4, 0, 0.35, 0)
	noBtn.Position = UDim2.new(0.55, 0, 0.55, 0)
	noBtn.BackgroundColor3 = GREEN
	noBtn.Font = FONT
	noBtn.TextScaled = true
	noBtn.TextColor3 = Color3.new(1, 1, 1)
	noBtn.Text = "Cancel"
	noBtn.BorderSizePixel = 0
	noBtn.Parent = confirmDialog
	addCorner(noBtn)
	noBtn.Activated:Connect(function()
		pendingDiscardUuid = nil
		confirmDialog.Visible = false
	end)
end

function BuilderController.start()
	deps.Net.onceProfileLoaded(function(profile: any)
		if profile then
			creatures = profile.creatures or {}
			inventory = profile.inventory or {}
			refreshAll()
		end
	end)

	deps.Net.on(Constants.Remotes.InventoryChanged, function(data: any)
		if data then
			inventory = data
			refreshAll()
		end
	end)

	deps.Net.on(Constants.Remotes.CreatureChanged, function(idx: number, data: any)
		if idx and data then
			creatures[idx] = data
			if idx == selectedCreatureIdx then
				refreshAll()
			end
		end
	end)
end

return BuilderController
