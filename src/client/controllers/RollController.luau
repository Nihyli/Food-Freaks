--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local BuildVisuals = require(Shared:WaitForChild("BuildVisuals"))
local BodyPartDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("BodyPartDefinitions"))

local RollController = {}

local CREAM = Color3.fromRGB(255, 245, 230)
local DARK = Color3.fromRGB(60, 40, 20)
local ORANGE = Color3.fromRGB(255, 140, 50)
local RED = Color3.fromRGB(220, 50, 50)
local FONT = Enum.Font.GothamBold
local CORNER = UDim.new(0, 10)

local deps: { [string]: any } = {}
local overlay: Frame = nil :: any
local burstFrame: Frame = nil :: any
local viewport: ViewportFrame = nil :: any
local viewportCamera: Camera = nil :: any
local nameLabel: TextLabel = nil :: any
local rarityLabel: TextLabel = nil :: any
local traitLabel: TextLabel = nil :: any
local rollButton: TextButton = nil :: any
local oddsPanel: Frame = nil :: any
local oddsToggle: TextButton = nil :: any
local animating = false
local spinConn: RBXScriptConnection? = nil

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

local function stopSpin()
	if spinConn then
		spinConn:Disconnect()
		spinConn = nil
	end
end

local function clearViewport()
	stopSpin()
	for _, child in viewport:GetChildren() do
		if child ~= viewportCamera then
			child:Destroy()
		end
	end
end

local function playReveal(data: any)
	if animating then
		return
	end
	animating = true
	rollButton.Active = false
	rollButton.BackgroundColor3 = Color3.fromRGB(120, 110, 100)

	local defId = data.defId or data.d
	local rarity: number = data.rarity or data.r or 1
	local trait = data.trait or data.t
	local partName = ""
	local def = BodyPartDefinitions[defId]
	if def then
		partName = def.displayName or defId
	end

	local rarityColor = Constants.RARITY_COLORS[rarity] or Constants.RARITY_COLORS[1]
	local isEpicPlus = rarity >= 4
	local revealTime = if isEpicPlus then 2.5 else 1.6

	-- Setup overlay
	overlay.Visible = true
	overlay.BackgroundTransparency = 0.3

	-- Burst
	burstFrame.BackgroundColor3 = rarityColor
	burstFrame.Size = UDim2.fromScale(0, 0)
	burstFrame.Position = UDim2.fromScale(0.5, 0.5)
	burstFrame.BackgroundTransparency = 0.5

	local burstTween = TweenService:Create(
		burstFrame,
		TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(1.5, 1.5), BackgroundTransparency = 0.85 }
	)
	burstTween:Play()

	-- Part model
	clearViewport()
	if def then
		local ok, model = pcall(BuildVisuals.buildPart, def, rarity)
		if ok and model then
			model:PivotTo(CFrame.new(0, 1, 0))
			model.Parent = viewport
			spinConn = RunService.RenderStepped:Connect(function(dt: number)
				if model and model.PrimaryPart then
					model:PivotTo(model:GetPivot() * CFrame.Angles(0, dt * 2.5, 0))
				end
			end)
		end
	end

	-- Text reveals
	nameLabel.Text = partName
	nameLabel.TextTransparency = 1
	rarityLabel.Text = Constants.RARITY_NAMES[rarity] or "Unknown"
	rarityLabel.TextColor3 = rarityColor
	rarityLabel.TextTransparency = 1
	traitLabel.Text = if trait then tostring(trait) else ""
	traitLabel.TextTransparency = 1

	task.delay(0.3, function()
		TweenService:Create(nameLabel, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	end)
	task.delay(0.5, function()
		TweenService:Create(rarityLabel, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	end)
	task.delay(0.7, function()
		TweenService:Create(traitLabel, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	end)

	if isEpicPlus then
		task.delay(0.8, function()
			-- Extra flare pulse for epic+
			local pulse = TweenService:Create(
				burstFrame,
				TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 2, true),
				{ BackgroundTransparency = 0.4 }
			)
			pulse:Play()
		end)
	end

	-- Play audio
	if deps.AudioController then
		local soundKey = if isEpicPlus then "rollEpic" else "rollReveal"
		pcall(deps.AudioController.play, soundKey)
	end

	task.delay(revealTime, function()
		animating = false
		rollButton.Active = true
		rollButton.BackgroundColor3 = ORANGE
	end)
end

local function buildOddsContent(odds: any)
	for _, child in oddsPanel:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	if not odds then
		return
	end

	local y = 30
	for i = 1, 6 do
		local pct = odds[i] or odds[Constants.RARITY_NAMES[i]]
		if pct then
			local row = Instance.new("TextLabel")
			row.Size = UDim2.new(0.9, 0, 0, 22)
			row.Position = UDim2.new(0.05, 0, 0, y)
			row.BackgroundTransparency = 1
			row.Font = FONT
			row.TextScaled = true
			row.TextColor3 = Constants.RARITY_COLORS[i] or DARK
			row.Text = (Constants.RARITY_NAMES[i] or "?") .. ": " .. string.format("%.2f%%", pct * 100)
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.Parent = oddsPanel
			addSizeConstraint(row, 14)
			y += 24
		end
	end
end

function RollController.init(initDeps: { [string]: any })
	deps = initDeps
	local overlayLayer = deps.UIController.getLayer("OverlayLayer")

	overlay = Instance.new("Frame")
	overlay.Name = "RollOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.new(0, 0, 0)
	overlay.BackgroundTransparency = 0.3
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.Parent = overlayLayer

	burstFrame = Instance.new("Frame")
	burstFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	burstFrame.Position = UDim2.fromScale(0.5, 0.5)
	burstFrame.Size = UDim2.fromScale(0, 0)
	burstFrame.BackgroundColor3 = Constants.RARITY_COLORS[1]
	burstFrame.BackgroundTransparency = 0.5
	burstFrame.BorderSizePixel = 0
	burstFrame.Parent = overlay
	addCorner(burstFrame)

	viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.new(0, 200, 0, 200)
	viewport.Position = UDim2.fromScale(0.5, 0.4)
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.BackgroundColor3 = Color3.fromRGB(40, 35, 50)
	viewport.BackgroundTransparency = 0.3
	viewport.BorderSizePixel = 0
	viewport.Parent = overlay
	addCorner(viewport)

	viewportCamera = Instance.new("Camera")
	viewportCamera.CFrame = CFrame.new(Vector3.new(0, 2, 4), Vector3.new(0, 1, 0))
	viewportCamera.Parent = viewport
	viewport.CurrentCamera = viewportCamera

	nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(0.6, 0, 0, 30)
	nameLabel.Position = UDim2.new(0.2, 0, 0.62, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = FONT
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.Text = ""
	nameLabel.Parent = overlay
	addSizeConstraint(nameLabel, 28)

	rarityLabel = Instance.new("TextLabel")
	rarityLabel.Size = UDim2.new(0.4, 0, 0, 24)
	rarityLabel.Position = UDim2.new(0.3, 0, 0.62, 34)
	rarityLabel.BackgroundTransparency = 1
	rarityLabel.Font = FONT
	rarityLabel.TextScaled = true
	rarityLabel.TextColor3 = Constants.RARITY_COLORS[1]
	rarityLabel.Text = ""
	rarityLabel.Parent = overlay
	addSizeConstraint(rarityLabel, 22)

	traitLabel = Instance.new("TextLabel")
	traitLabel.Size = UDim2.new(0.3, 0, 0, 22)
	traitLabel.Position = UDim2.new(0.35, 0, 0.62, 60)
	traitLabel.BackgroundTransparency = 1
	traitLabel.Font = FONT
	traitLabel.TextScaled = true
	traitLabel.TextColor3 = ORANGE
	traitLabel.Text = ""
	traitLabel.Parent = overlay
	addSizeConstraint(traitLabel, 18)

	-- Roll again button
	rollButton = Instance.new("TextButton")
	rollButton.Size = UDim2.new(0, 160, 0, 50)
	rollButton.Position = UDim2.new(0.5, 0, 0.85, 0)
	rollButton.AnchorPoint = Vector2.new(0.5, 0)
	rollButton.BackgroundColor3 = ORANGE
	rollButton.Font = FONT
	rollButton.TextScaled = true
	rollButton.TextColor3 = Color3.new(1, 1, 1)
	rollButton.Text = "Roll Again (25)"
	rollButton.BorderSizePixel = 0
	rollButton.Parent = overlay
	addCorner(rollButton)
	local rollSc = Instance.new("UITextSizeConstraint")
	rollSc.MinTextSize = 12
	rollSc.MaxTextSize = 22
	rollSc.Parent = rollButton

	rollButton.Activated:Connect(function()
		if animating then
			return
		end
		deps.Net.fire(Constants.Remotes.RollPart)
	end)

	-- Close overlay button
	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 44, 0, 44)
	closeBtn.Position = UDim2.new(1, -50, 0, 10)
	closeBtn.BackgroundColor3 = RED
	closeBtn.Font = FONT
	closeBtn.TextScaled = true
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Text = "X"
	closeBtn.BorderSizePixel = 0
	closeBtn.Parent = overlay
	addCorner(closeBtn)
	closeBtn.Activated:Connect(function()
		if not animating then
			overlay.Visible = false
			stopSpin()
			clearViewport()
		end
	end)

	-- Odds toggle button
	oddsToggle = Instance.new("TextButton")
	oddsToggle.Size = UDim2.new(0, 100, 0, 36)
	oddsToggle.Position = UDim2.new(0, 10, 0.85, 0)
	oddsToggle.BackgroundColor3 = Color3.fromRGB(80, 70, 60)
	oddsToggle.Font = FONT
	oddsToggle.TextScaled = true
	oddsToggle.TextColor3 = Color3.new(1, 1, 1)
	oddsToggle.Text = "Odds"
	oddsToggle.BorderSizePixel = 0
	oddsToggle.Parent = overlay
	addCorner(oddsToggle)
	local oddsSc = Instance.new("UITextSizeConstraint")
	oddsSc.MinTextSize = 12
	oddsSc.MaxTextSize = 16
	oddsSc.Parent = oddsToggle

	-- Odds panel
	oddsPanel = Instance.new("Frame")
	oddsPanel.Name = "OddsPanel"
	oddsPanel.Size = UDim2.new(0, 200, 0, 200)
	oddsPanel.Position = UDim2.new(0, 10, 0.85, -205)
	oddsPanel.BackgroundColor3 = CREAM
	oddsPanel.BorderSizePixel = 0
	oddsPanel.Visible = false
	oddsPanel.Parent = overlay
	addCorner(oddsPanel)

	local oddsTitle = Instance.new("TextLabel")
	oddsTitle.Size = UDim2.new(0.9, 0, 0, 24)
	oddsTitle.Position = UDim2.new(0.05, 0, 0, 4)
	oddsTitle.BackgroundTransparency = 1
	oddsTitle.Font = FONT
	oddsTitle.TextScaled = true
	oddsTitle.TextColor3 = DARK
	oddsTitle.Text = "Drop Rates"
	oddsTitle.Parent = oddsPanel
	addSizeConstraint(oddsTitle, 18)

	oddsToggle.Activated:Connect(function()
		oddsPanel.Visible = not oddsPanel.Visible
	end)
end

function RollController.start()
	deps.Net.on(Constants.Remotes.RollResult, function(data: any)
		if data then
			if data.odds then
				buildOddsContent(data.odds)
			end
			playReveal(data)
		end
	end)
end

return RollController
