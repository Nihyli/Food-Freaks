--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local FormatNumber = require(Shared:WaitForChild("util"):WaitForChild("FormatNumber"))

local RaidHudController = {}

local ORANGE = Color3.fromRGB(255, 140, 50)
local RED = Color3.fromRGB(220, 50, 50)
local YELLOW = Color3.fromRGB(255, 200, 40)
local CREAM = Color3.fromRGB(255, 245, 230)
local DARK = Color3.fromRGB(60, 40, 20)
local GREEN = Color3.fromRGB(80, 200, 80)
local FONT = Enum.Font.GothamBold
local CORNER = UDim.new(0, 10)

local deps: { [string]: any } = {}

-- Target panel
local targetPanel: Frame = nil :: any
local targetScroll: ScrollingFrame = nil :: any

-- Active raid HUD
local raidHud: Frame = nil :: any
local timerBar: Frame = nil :: any
local timerFill: Frame = nil :: any
local timerLabel: TextLabel = nil :: any
local attackerContainer: Frame = nil :: any
local defenderContainer: Frame = nil :: any
local pantryBarFill: Frame = nil :: any
local pantryLabel: TextLabel = nil :: any

-- Results overlay
local resultsOverlay: Frame = nil :: any
local resultBanner: TextLabel = nil :: any
local lootLabel: TextLabel = nil :: any
local trophyDeltaLabel: TextLabel = nil :: any

local timerConn: RBXScriptConnection? = nil
local raidState: any = nil
local healthBarRefs: { [string]: { bar: Frame, label: TextLabel, frame: Frame } } = {}
local pickModeCallback: ((string) -> ())? = nil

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

local function createHealthBar(parent: Frame, name: string, hp: number, maxHp: number, color: Color3, id: string): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 28)
	row.BackgroundColor3 = Color3.fromRGB(50, 45, 40)
	row.BorderSizePixel = 0
	row.Parent = parent
	addCorner(row)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(math.clamp(hp / math.max(maxHp, 1), 0, 1), 0, 1, 0)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = row
	addCorner(fill)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -6, 1, 0)
	lbl.Position = UDim2.new(0, 3, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = FONT
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = name .. " " .. tostring(math.floor(hp)) .. "/" .. tostring(math.floor(maxHp))
	lbl.Parent = row
	addSizeConstraint(lbl, 13)

	-- Click handler for pick mode
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.Parent = row
	btn.Activated:Connect(function()
		if pickModeCallback then
			local cb = pickModeCallback
			pickModeCallback = nil
			cb(id)
		end
	end)

	healthBarRefs[id] = { bar = fill, label = lbl, frame = row }
	return row
end

local function buildTargetRows(targets: { any })
	clearChildren(targetScroll)
	healthBarRefs = {}

	for i, target in targets do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 50)
		row.BackgroundColor3 = Color3.fromRGB(245, 238, 225)
		row.BorderSizePixel = 0
		row.LayoutOrder = i
		row.Parent = targetScroll
		addCorner(row)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.35, -5, 1, 0)
		nameLbl.Position = UDim2.new(0, 8, 0, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = FONT
		nameLbl.TextScaled = true
		nameLbl.TextColor3 = DARK
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Text = target.name or "???"
		nameLbl.Parent = row
		addSizeConstraint(nameLbl, 16)

		local trophyLbl = Instance.new("TextLabel")
		trophyLbl.Size = UDim2.new(0.15, 0, 1, 0)
		trophyLbl.Position = UDim2.new(0.35, 0, 0, 0)
		trophyLbl.BackgroundTransparency = 1
		trophyLbl.Font = FONT
		trophyLbl.TextScaled = true
		trophyLbl.TextColor3 = YELLOW
		trophyLbl.Text = FormatNumber.commaFormat(target.trophies or 0)
		trophyLbl.Parent = row
		addSizeConstraint(trophyLbl, 14)

		-- Loot tier badge
		local tierColors: { [string]: Color3 } = {
			low = Color3.fromRGB(120, 120, 120),
			med = Color3.fromRGB(60, 130, 255),
			high = Color3.fromRGB(255, 200, 40),
		}
		local tierBadge = Instance.new("TextLabel")
		tierBadge.Size = UDim2.new(0.15, 0, 0.6, 0)
		tierBadge.Position = UDim2.new(0.55, 0, 0.2, 0)
		tierBadge.BackgroundColor3 = tierColors[target.lootTier] or tierColors.low
		tierBadge.Font = FONT
		tierBadge.TextScaled = true
		tierBadge.TextColor3 = Color3.new(1, 1, 1)
		tierBadge.Text = string.upper(target.lootTier or "?")
		tierBadge.Parent = row
		addCorner(tierBadge)
		addSizeConstraint(tierBadge, 12)

		-- Attack button
		local atkBtn = Instance.new("TextButton")
		atkBtn.Size = UDim2.new(0.22, -8, 0.7, 0)
		atkBtn.Position = UDim2.new(0.75, 0, 0.15, 0)
		atkBtn.BackgroundColor3 = RED
		atkBtn.Font = FONT
		atkBtn.TextScaled = true
		atkBtn.TextColor3 = Color3.new(1, 1, 1)
		atkBtn.Text = "Attack!"
		atkBtn.BorderSizePixel = 0
		atkBtn.Parent = row
		addCorner(atkBtn)
		local sc = Instance.new("UITextSizeConstraint")
		sc.MinTextSize = 12
		sc.MaxTextSize = 16
		sc.Parent = atkBtn
		atkBtn.Activated:Connect(function()
			deps.Net.fire(Constants.Remotes.StartRaid, target.userId or target.plotId)
		end)
	end

	targetScroll.CanvasSize = UDim2.new(0, 0, 0, #targets * 54)
end

local function updateRaidTimer()
	if timerConn then
		timerConn:Disconnect()
		timerConn = nil
	end
	if not raidState or not raidState.endsAt then
		return
	end
	timerConn = RunService.Heartbeat:Connect(function()
		if not raidState or not raidState.endsAt then
			return
		end
		local remaining = raidState.endsAt - deps.UIController.serverNow()
		if remaining <= 0 then
			timerFill.Size = UDim2.fromScale(0, 1)
			timerLabel.Text = "0:00"
			return
		end
		local total = Constants.RAID_DURATION
		timerFill.Size = UDim2.new(math.clamp(remaining / total, 0, 1), 0, 1, 0)
		timerLabel.Text = string.format("%d:%02d", math.floor(remaining / 60), math.floor(remaining % 60))
	end)
end

local function buildCombatantBars()
	clearChildren(attackerContainer)
	clearChildren(defenderContainer)
	healthBarRefs = {}

	if not raidState then
		return
	end
	if raidState.attackers then
		for _, c in raidState.attackers do
			createHealthBar(attackerContainer, c.name, c.hp, c.maxHp, GREEN, c.id)
		end
	end
	if raidState.defenders then
		for _, c in raidState.defenders do
			createHealthBar(defenderContainer, c.name, c.hp, c.maxHp, RED, c.id)
		end
	end
end

function RaidHudController.enterPickMode(callback: (string) -> ())
	pickModeCallback = callback
end

function RaidHudController.exitPickMode()
	pickModeCallback = nil
end

function RaidHudController.isInRaid(): boolean
	return raidState ~= nil and raidState.phase == "Active"
end

function RaidHudController.getRaidState(): any
	return raidState
end

function RaidHudController.init(initDeps: { [string]: any })
	deps = initDeps
	local panelLayer = deps.UIController.getLayer("PanelLayer")
	local hudLayer = deps.UIController.getLayer("HudLayer")
	local overlayLayer = deps.UIController.getLayer("OverlayLayer")

	-- Target list panel
	targetPanel = Instance.new("Frame")
	targetPanel.Name = "RaidTargetsPanel"
	targetPanel.Size = UDim2.new(0.85, 0, 0.8, 0)
	targetPanel.Position = UDim2.fromScale(0.5, 0.5)
	targetPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	targetPanel.BackgroundColor3 = CREAM
	targetPanel.BorderSizePixel = 0
	targetPanel.Parent = panelLayer
	addCorner(targetPanel)
	deps.UIController.registerPanel("raid", targetPanel)

	local raidTitle = Instance.new("TextLabel")
	raidTitle.Size = UDim2.new(0.5, 0, 0, 36)
	raidTitle.Position = UDim2.new(0.05, 0, 0, 8)
	raidTitle.BackgroundTransparency = 1
	raidTitle.Font = FONT
	raidTitle.TextScaled = true
	raidTitle.TextColor3 = DARK
	raidTitle.Text = "Raid Targets"
	raidTitle.Parent = targetPanel
	addSizeConstraint(raidTitle, 26)

	local raidClose = Instance.new("TextButton")
	raidClose.Size = UDim2.new(0, 44, 0, 44)
	raidClose.Position = UDim2.new(1, -50, 0, 6)
	raidClose.BackgroundColor3 = RED
	raidClose.Font = FONT
	raidClose.TextScaled = true
	raidClose.TextColor3 = Color3.new(1, 1, 1)
	raidClose.Text = "X"
	raidClose.BorderSizePixel = 0
	raidClose.Parent = targetPanel
	addCorner(raidClose)
	raidClose.Activated:Connect(function()
		deps.UIController.close()
	end)

	targetScroll = Instance.new("ScrollingFrame")
	targetScroll.Size = UDim2.new(0.9, 0, 0.8, 0)
	targetScroll.Position = UDim2.new(0.05, 0, 0, 50)
	targetScroll.BackgroundTransparency = 1
	targetScroll.ScrollBarThickness = 6
	targetScroll.BorderSizePixel = 0
	targetScroll.Parent = targetPanel

	local tLayout = Instance.new("UIListLayout")
	tLayout.Padding = UDim.new(0, 4)
	tLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tLayout.Parent = targetScroll

	-- Active raid HUD
	raidHud = Instance.new("Frame")
	raidHud.Name = "RaidHud"
	raidHud.Size = UDim2.new(0.7, 0, 0.45, 0)
	raidHud.Position = UDim2.fromScale(0.5, 0)
	raidHud.AnchorPoint = Vector2.new(0.5, 0)
	raidHud.BackgroundColor3 = Color3.fromRGB(30, 25, 35)
	raidHud.BackgroundTransparency = 0.2
	raidHud.BorderSizePixel = 0
	raidHud.Visible = false
	raidHud.Parent = hudLayer
	addCorner(raidHud)

	-- Timer bar
	timerBar = Instance.new("Frame")
	timerBar.Size = UDim2.new(0.95, 0, 0, 20)
	timerBar.Position = UDim2.new(0.025, 0, 0, 6)
	timerBar.BackgroundColor3 = Color3.fromRGB(60, 55, 50)
	timerBar.BorderSizePixel = 0
	timerBar.Parent = raidHud
	addCorner(timerBar)

	timerFill = Instance.new("Frame")
	timerFill.Size = UDim2.fromScale(1, 1)
	timerFill.BackgroundColor3 = ORANGE
	timerFill.BorderSizePixel = 0
	timerFill.Parent = timerBar
	addCorner(timerFill)

	timerLabel = Instance.new("TextLabel")
	timerLabel.Size = UDim2.fromScale(1, 1)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = FONT
	timerLabel.TextScaled = true
	timerLabel.TextColor3 = Color3.new(1, 1, 1)
	timerLabel.Text = "0:00"
	timerLabel.Parent = timerBar
	addSizeConstraint(timerLabel, 14)

	-- Attacker container (left)
	attackerContainer = Instance.new("Frame")
	attackerContainer.Size = UDim2.new(0.46, 0, 0.65, 0)
	attackerContainer.Position = UDim2.new(0.025, 0, 0, 30)
	attackerContainer.BackgroundTransparency = 1
	attackerContainer.Parent = raidHud

	local aLayout = Instance.new("UIListLayout")
	aLayout.Padding = UDim.new(0, 3)
	aLayout.Parent = attackerContainer

	-- Defender container (right)
	defenderContainer = Instance.new("Frame")
	defenderContainer.Size = UDim2.new(0.46, 0, 0.65, 0)
	defenderContainer.Position = UDim2.new(0.505, 0, 0, 30)
	defenderContainer.BackgroundTransparency = 1
	defenderContainer.Parent = raidHud

	local dLayout = Instance.new("UIListLayout")
	dLayout.Padding = UDim.new(0, 3)
	dLayout.Parent = defenderContainer

	-- Pantry bar (bottom of raid HUD)
	local pantryBg = Instance.new("Frame")
	pantryBg.Size = UDim2.new(0.95, 0, 0, 22)
	pantryBg.Position = UDim2.new(0.025, 0, 1, -28)
	pantryBg.BackgroundColor3 = Color3.fromRGB(60, 55, 50)
	pantryBg.BorderSizePixel = 0
	pantryBg.Parent = raidHud
	addCorner(pantryBg)

	pantryBarFill = Instance.new("Frame")
	pantryBarFill.Size = UDim2.fromScale(1, 1)
	pantryBarFill.BackgroundColor3 = YELLOW
	pantryBarFill.BorderSizePixel = 0
	pantryBarFill.Parent = pantryBg
	addCorner(pantryBarFill)

	pantryLabel = Instance.new("TextLabel")
	pantryLabel.Size = UDim2.fromScale(1, 1)
	pantryLabel.BackgroundTransparency = 1
	pantryLabel.Font = FONT
	pantryLabel.TextScaled = true
	pantryLabel.TextColor3 = DARK
	pantryLabel.Text = "Pantry"
	pantryLabel.Parent = pantryBg
	addSizeConstraint(pantryLabel, 13)

	-- Results overlay
	resultsOverlay = Instance.new("Frame")
	resultsOverlay.Name = "RaidResults"
	resultsOverlay.Size = UDim2.fromScale(1, 1)
	resultsOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
	resultsOverlay.BackgroundTransparency = 0.4
	resultsOverlay.Visible = false
	resultsOverlay.BorderSizePixel = 0
	resultsOverlay.Parent = overlayLayer

	local resultsCard = Instance.new("Frame")
	resultsCard.Size = UDim2.new(0.6, 0, 0.5, 0)
	resultsCard.Position = UDim2.fromScale(0.5, 0.5)
	resultsCard.AnchorPoint = Vector2.new(0.5, 0.5)
	resultsCard.BackgroundColor3 = CREAM
	resultsCard.BorderSizePixel = 0
	resultsCard.Parent = resultsOverlay
	addCorner(resultsCard)

	resultBanner = Instance.new("TextLabel")
	resultBanner.Size = UDim2.new(0.8, 0, 0.25, 0)
	resultBanner.Position = UDim2.new(0.1, 0, 0.05, 0)
	resultBanner.BackgroundTransparency = 1
	resultBanner.Font = FONT
	resultBanner.TextScaled = true
	resultBanner.TextColor3 = GREEN
	resultBanner.Text = "Victory!"
	resultBanner.Parent = resultsCard
	addSizeConstraint(resultBanner, 42)

	lootLabel = Instance.new("TextLabel")
	lootLabel.Size = UDim2.new(0.8, 0, 0.15, 0)
	lootLabel.Position = UDim2.new(0.1, 0, 0.35, 0)
	lootLabel.BackgroundTransparency = 1
	lootLabel.Font = FONT
	lootLabel.TextScaled = true
	lootLabel.TextColor3 = ORANGE
	lootLabel.Text = "Loot: 0"
	lootLabel.Parent = resultsCard
	addSizeConstraint(lootLabel, 28)

	trophyDeltaLabel = Instance.new("TextLabel")
	trophyDeltaLabel.Size = UDim2.new(0.8, 0, 0.12, 0)
	trophyDeltaLabel.Position = UDim2.new(0.1, 0, 0.52, 0)
	trophyDeltaLabel.BackgroundTransparency = 1
	trophyDeltaLabel.Font = FONT
	trophyDeltaLabel.TextScaled = true
	trophyDeltaLabel.TextColor3 = YELLOW
	trophyDeltaLabel.Text = "Trophies: +0"
	trophyDeltaLabel.Parent = resultsCard
	addSizeConstraint(trophyDeltaLabel, 24)

	local continueBtn = Instance.new("TextButton")
	continueBtn.Size = UDim2.new(0.4, 0, 0.18, 0)
	continueBtn.Position = UDim2.new(0.3, 0, 0.72, 0)
	continueBtn.BackgroundColor3 = ORANGE
	continueBtn.Font = FONT
	continueBtn.TextScaled = true
	continueBtn.TextColor3 = Color3.new(1, 1, 1)
	continueBtn.Text = "Continue"
	continueBtn.BorderSizePixel = 0
	continueBtn.Parent = resultsCard
	addCorner(continueBtn)
	local contSc = Instance.new("UITextSizeConstraint")
	contSc.MinTextSize = 12
	contSc.MaxTextSize = 26
	contSc.Parent = continueBtn
	continueBtn.Activated:Connect(function()
		resultsOverlay.Visible = false
	end)
end

function RaidHudController.start()
	deps.Net.on(Constants.Remotes.RaidTargets, function(data: any)
		if data and data.targets then
			buildTargetRows(data.targets)
		elseif data and typeof(data) == "table" then
			buildTargetRows(data)
		end
	end)

	deps.Net.on(Constants.Remotes.RaidStateChanged, function(data: any)
		raidState = data
		if not data then
			raidHud.Visible = false
			return
		end
		if data.phase == "Active" then
			deps.UIController.close()
			raidHud.Visible = true
			buildCombatantBars()
			if data.pantry then
				local ratio = math.clamp(data.pantry.hp / math.max(data.pantry.maxHp, 1), 0, 1)
				pantryBarFill.Size = UDim2.new(ratio, 0, 1, 0)
				pantryLabel.Text = "Pantry " .. tostring(math.floor(data.pantry.hp)) .. "/" .. tostring(math.floor(data.pantry.maxHp))
			end
			updateRaidTimer()
		else
			raidHud.Visible = false
			if timerConn then
				timerConn:Disconnect()
				timerConn = nil
			end
		end
	end)

	deps.Net.on(Constants.Remotes.CombatEvents, function(events: any)
		if not events then
			return
		end
		for _, event in events do
			if event.kind == "damage" then
				local ref = healthBarRefs[event.targetId]
				if ref then
					-- Parse current HP from label or just decrement visually
					local currentText = ref.label.Text
					local name = string.match(currentText, "^(.+) %d") or ""
					local oldHp = tonumber(string.match(currentText, "(%d+)/%d+$")) or 0
					local maxHp = tonumber(string.match(currentText, "%d+/(%d+)$")) or 1
					local newHp = math.max(oldHp - event.amount, 0)
					ref.bar.Size = UDim2.new(math.clamp(newHp / math.max(maxHp, 1), 0, 1), 0, 1, 0)
					ref.label.Text = name .. " " .. tostring(math.floor(newHp)) .. "/" .. tostring(math.floor(maxHp))
				end
			elseif event.kind == "death" then
				local ref = healthBarRefs[event.targetId]
				if ref then
					ref.bar.Size = UDim2.fromScale(0, 1)
					ref.frame.BackgroundTransparency = 0.5
				end
			elseif event.kind == "objective" then
				local ratio = math.clamp(event.hp / math.max(event.maxHp, 1), 0, 1)
				pantryBarFill.Size = UDim2.new(ratio, 0, 1, 0)
				pantryLabel.Text = "Pantry " .. tostring(math.floor(event.hp)) .. "/" .. tostring(math.floor(event.maxHp))
			end
		end
	end)

	deps.Net.on(Constants.Remotes.RaidResult, function(data: any)
		if not data then
			return
		end
		raidHud.Visible = false
		if timerConn then
			timerConn:Disconnect()
			timerConn = nil
		end
		raidState = nil

		local won = data.won or false
		resultBanner.Text = if won then "Victory!" else "Defeated..."
		resultBanner.TextColor3 = if won then GREEN else RED

		-- Loot count-up animation
		local finalLoot = data.loot or 0
		lootLabel.Text = "Loot: 0"
		task.spawn(function()
			local steps = 20
			for step = 1, steps do
				local progress = step / steps
				lootLabel.Text = "Loot: " .. FormatNumber.abbreviate(math.floor(finalLoot * progress))
				task.wait(0.05)
			end
			lootLabel.Text = "Loot: " .. FormatNumber.abbreviate(finalLoot)
		end)

		local delta = data.trophyDelta or 0
		local sign = if delta >= 0 then "+" else ""
		trophyDeltaLabel.Text = "Trophies: " .. sign .. tostring(delta)
		trophyDeltaLabel.TextColor3 = if delta >= 0 then YELLOW else RED

		if deps.AudioController then
			pcall(deps.AudioController.play, if won then "raidWin" else "raidLose")
		end

		resultsOverlay.Visible = true
	end)
end

return RaidHudController
