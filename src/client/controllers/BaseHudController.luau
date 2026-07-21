--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local FormatNumber = require(Shared:WaitForChild("util"):WaitForChild("FormatNumber"))

local BaseHudController = {}

local ORANGE = Color3.fromRGB(255, 140, 50)
local RED = Color3.fromRGB(220, 50, 50)
local YELLOW = Color3.fromRGB(255, 200, 40)
local CREAM = Color3.fromRGB(255, 245, 230)
local DARK = Color3.fromRGB(60, 40, 20)
local GREEN = Color3.fromRGB(80, 200, 80)
local FONT = Enum.Font.GothamBold
local CORNER = UDim.new(0, 10)

local deps: { [string]: any } = {}

local bankedLabel: TextLabel = nil :: any
local unbankedLabel: TextLabel = nil :: any
local trophyLabel: TextLabel = nil :: any
local productionFill: Frame = nil :: any
local productionLabel: TextLabel = nil :: any
local shieldChip: Frame = nil :: any
local shieldLabel: TextLabel = nil :: any
local upgradeLabels: { [string]: TextLabel } = {}
local baseState: any = nil
local shieldConn: RBXScriptConnection? = nil

local function addCorner(parent: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = CORNER
	c.Parent = parent
end

local function addSizeConstraint(parent: TextLabel, max: number)
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize = 12
	c.MaxTextSize = max
	c.Parent = parent
end

local function makeLabel(parent: GuiObject, size: UDim2, pos: UDim2, text: string, color: Color3, max: number): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Font = FONT
	lbl.TextScaled = true
	lbl.TextColor3 = color
	lbl.Text = text
	lbl.Parent = parent
	addSizeConstraint(lbl, max)
	return lbl
end

local function makeButton(parent: GuiObject, text: string, color: Color3, size: UDim2, callback: () -> ()): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.BackgroundColor3 = color
	btn.BorderSizePixel = 0
	btn.Font = FONT
	btn.TextScaled = true
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Text = text
	btn.Parent = parent
	addCorner(btn)
	local sc = Instance.new("UITextSizeConstraint")
	sc.MinTextSize = 12
	sc.MaxTextSize = 20
	sc.Parent = btn
	btn.Activated:Connect(callback)
	return btn
end

local function updateShieldTimer()
	if shieldConn then
		shieldConn:Disconnect()
		shieldConn = nil
	end
	if not baseState or not baseState.shieldUntil then
		shieldChip.Visible = false
		return
	end
	local function tick()
		local remaining = baseState.shieldUntil - deps.UIController.serverNow()
		if remaining <= 0 then
			shieldChip.Visible = false
			if shieldConn then
				shieldConn:Disconnect()
				shieldConn = nil
			end
			return
		end
		shieldChip.Visible = true
		shieldLabel.Text = string.format("Shield %d:%02d", math.floor(remaining / 60), math.floor(remaining % 60))
	end
	tick()
	shieldConn = RunService.Heartbeat:Connect(tick)
end

function BaseHudController.init(initDeps: { [string]: any })
	deps = initDeps
	local hudLayer = deps.UIController.getLayer("HudLayer")
	local panelLayer = deps.UIController.getLayer("PanelLayer")

	-- Currency bar (top-left)
	local currencyBar = Instance.new("Frame")
	currencyBar.Name = "CurrencyBar"
	currencyBar.Size = UDim2.new(1, -20, 0, 36)
	currencyBar.Position = UDim2.new(0, 10, 0, 10)
	currencyBar.BackgroundTransparency = 1
	currencyBar.Parent = hudLayer

	local currencyLayout = Instance.new("UIListLayout")
	currencyLayout.FillDirection = Enum.FillDirection.Horizontal
	currencyLayout.Padding = UDim.new(0, 8)
	currencyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	currencyLayout.Parent = currencyBar

	local function makeChip(name: string, color: Color3, order: number): TextLabel
		local chip = Instance.new("Frame")
		chip.Name = name
		chip.Size = UDim2.new(0, 130, 0, 36)
		chip.BackgroundColor3 = color
		chip.BorderSizePixel = 0
		chip.LayoutOrder = order
		chip.Parent = currencyBar
		addCorner(chip)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -10, 1, 0)
		lbl.Position = UDim2.new(0, 5, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = FONT
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = "0"
		lbl.Parent = chip
		addSizeConstraint(lbl, 16)
		return lbl
	end

	bankedLabel = makeChip("Banked", ORANGE, 1)
	bankedLabel.Text = "Banked: 0"
	unbankedLabel = makeChip("Unbanked", RED, 2)
	unbankedLabel.Text = "Stealable! 0"
	trophyLabel = makeChip("Trophies", YELLOW, 3)
	trophyLabel.Text = "Trophies: 0"

	-- Bottom button bar
	local buttonBar = Instance.new("Frame")
	buttonBar.Name = "ButtonBar"
	buttonBar.Size = UDim2.new(0, 340, 0, 50)
	buttonBar.Position = UDim2.new(0.5, 0, 1, -10)
	buttonBar.AnchorPoint = Vector2.new(0.5, 1)
	buttonBar.BackgroundTransparency = 1
	buttonBar.Parent = hudLayer

	local btnLayout = Instance.new("UIListLayout")
	btnLayout.FillDirection = Enum.FillDirection.Horizontal
	btnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	btnLayout.Padding = UDim.new(0, 10)
	btnLayout.Parent = buttonBar

	makeButton(buttonBar, "Freaks", ORANGE, UDim2.new(0, 100, 0, 50), function()
		deps.UIController.open("builder")
	end)
	makeButton(buttonBar, "Raid", RED, UDim2.new(0, 100, 0, 50), function()
		deps.UIController.open("raid")
		deps.Net.fire(Constants.Remotes.RequestTargets)
	end)
	makeButton(buttonBar, "Quests", YELLOW, UDim2.new(0, 100, 0, 50), function()
		deps.UIController.open("quests")
	end)

	-- Base panel
	local basePanel = Instance.new("Frame")
	basePanel.Name = "BasePanel"
	basePanel.Size = UDim2.new(0.85, 0, 0.8, 0)
	basePanel.Position = UDim2.fromScale(0.5, 0.5)
	basePanel.AnchorPoint = Vector2.new(0.5, 0.5)
	basePanel.BackgroundColor3 = CREAM
	basePanel.BorderSizePixel = 0
	basePanel.Parent = panelLayer
	addCorner(basePanel)
	deps.UIController.registerPanel("base", basePanel)

	-- Close
	local closeBtn = makeButton(basePanel, "X", RED, UDim2.new(0, 44, 0, 44), function()
		deps.UIController.close()
	end)
	closeBtn.Position = UDim2.new(1, -50, 0, 6)

	makeLabel(basePanel, UDim2.new(0.5, 0, 0, 36), UDim2.new(0.05, 0, 0, 8), "Base", DARK, 28)

	-- Production bar
	local prodBg = Instance.new("Frame")
	prodBg.Size = UDim2.new(0.9, 0, 0, 26)
	prodBg.Position = UDim2.new(0.05, 0, 0, 55)
	prodBg.BackgroundColor3 = Color3.fromRGB(200, 190, 180)
	prodBg.BorderSizePixel = 0
	prodBg.Parent = basePanel
	addCorner(prodBg)

	productionFill = Instance.new("Frame")
	productionFill.Size = UDim2.fromScale(0, 1)
	productionFill.BackgroundColor3 = ORANGE
	productionFill.BorderSizePixel = 0
	productionFill.Parent = prodBg
	addCorner(productionFill)

	productionLabel = Instance.new("TextLabel")
	productionLabel.Size = UDim2.fromScale(1, 1)
	productionLabel.BackgroundTransparency = 1
	productionLabel.Font = FONT
	productionLabel.TextScaled = true
	productionLabel.TextColor3 = DARK
	productionLabel.Text = "0 / 0"
	productionLabel.Parent = prodBg
	addSizeConstraint(productionLabel, 14)

	-- Collect + Bank
	local actionRow = Instance.new("Frame")
	actionRow.Size = UDim2.new(0.9, 0, 0, 44)
	actionRow.Position = UDim2.new(0.05, 0, 0, 90)
	actionRow.BackgroundTransparency = 1
	actionRow.Parent = basePanel

	local actionLayout = Instance.new("UIListLayout")
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.Padding = UDim.new(0, 10)
	actionLayout.Parent = actionRow

	makeButton(actionRow, "Collect", GREEN, UDim2.new(0.48, 0, 1, 0), function()
		deps.Net.fire(Constants.Remotes.CollectProduction)
	end)
	makeButton(actionRow, "Bank", ORANGE, UDim2.new(0.48, 0, 1, 0), function()
		deps.Net.fire(Constants.Remotes.BankIngredients)
	end)

	-- Upgrade rows
	local function makeUpgradeRow(label: string, yPos: number, upgradeType: string): TextLabel
		local row = Instance.new("Frame")
		row.Size = UDim2.new(0.9, 0, 0, 44)
		row.Position = UDim2.new(0.05, 0, 0, yPos)
		row.BackgroundColor3 = Color3.fromRGB(240, 230, 215)
		row.BorderSizePixel = 0
		row.Parent = basePanel
		addCorner(row)

		local lbl = makeLabel(row, UDim2.new(0.55, -10, 1, 0), UDim2.new(0, 8, 0, 0), label .. " Lv.0", DARK, 16)
		lbl.TextXAlignment = Enum.TextXAlignment.Left

		makeButton(row, "Upgrade", GREEN, UDim2.new(0.3, 0, 0.8, 0), function()
			deps.Net.fire(Constants.Remotes.BuyUpgrade, upgradeType)
		end).Position = UDim2.new(0.65, 0, 0.1, 0)

		return lbl
	end

	upgradeLabels.production = makeUpgradeRow("Production", 145, "production")
	upgradeLabels.vault = makeUpgradeRow("Vault", 195, "vault")

	-- Shield timer chip
	shieldChip = Instance.new("Frame")
	shieldChip.Size = UDim2.new(0.4, 0, 0, 28)
	shieldChip.Position = UDim2.new(0.05, 0, 0, 250)
	shieldChip.BackgroundColor3 = Color3.fromRGB(100, 160, 255)
	shieldChip.BorderSizePixel = 0
	shieldChip.Visible = false
	shieldChip.Parent = basePanel
	addCorner(shieldChip)

	shieldLabel = makeLabel(shieldChip, UDim2.new(1, -10, 1, 0), UDim2.new(0, 5, 0, 0), "Shield 0:00", Color3.new(1, 1, 1), 14)

	-- Quest panel stub
	local questPanel = Instance.new("Frame")
	questPanel.Name = "QuestPanel"
	questPanel.Size = UDim2.new(0.85, 0, 0.8, 0)
	questPanel.Position = UDim2.fromScale(0.5, 0.5)
	questPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	questPanel.BackgroundColor3 = CREAM
	questPanel.BorderSizePixel = 0
	questPanel.Parent = panelLayer
	addCorner(questPanel)
	makeLabel(questPanel, UDim2.new(0.5, 0, 0, 36), UDim2.new(0.05, 0, 0, 8), "Quests", DARK, 28)
	local qClose = makeButton(questPanel, "X", RED, UDim2.new(0, 44, 0, 44), function()
		deps.UIController.close()
	end)
	qClose.Position = UDim2.new(1, -50, 0, 6)
	deps.UIController.registerPanel("quests", questPanel)
end

function BaseHudController.start()
	deps.Net.on(Constants.Remotes.CurrencyChanged, function(data: any)
		if not data then
			return
		end
		bankedLabel.Text = "Banked: " .. FormatNumber.abbreviate(data.banked or 0)
		unbankedLabel.Text = "Stealable! " .. FormatNumber.abbreviate(data.unbanked or 0)
		trophyLabel.Text = "Trophies: " .. FormatNumber.commaFormat(data.trophies or 0)
	end)

	deps.Net.on(Constants.Remotes.BaseState, function(data: any)
		baseState = data
		if not data then
			return
		end
		local pending = data.pendingProduction or 0
		local cap = math.max(data.pendingCap or 1, 1)
		productionFill.Size = UDim2.new(math.clamp(pending / cap, 0, 1), 0, 1, 0)
		productionLabel.Text = FormatNumber.abbreviate(pending) .. " / " .. FormatNumber.abbreviate(cap)
		if data.productionLevel then
			upgradeLabels.production.Text = "Production Lv." .. tostring(data.productionLevel)
		end
		if data.vaultLevel then
			upgradeLabels.vault.Text = "Vault Lv." .. tostring(data.vaultLevel)
		end
		updateShieldTimer()
	end)
end

return BaseHudController
