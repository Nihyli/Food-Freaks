--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local QuestDefinitions = require(Shared:WaitForChild("defs"):WaitForChild("QuestDefinitions"))

local OnboardingController = {}

local deps: { [string]: any } = nil :: any
local player = Players.LocalPlayer :: Player
local playerGui: PlayerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local questData: { [string]: { p: number, c: boolean } } = {}
local overlayGui: ScreenGui? = nil
local questGui: ScreenGui? = nil
local questListFrame: ScrollingFrame? = nil
local questPanel: Frame? = nil
local captionLabel: TextLabel? = nil
local arrowImage: ImageLabel? = nil
local beginButton: TextButton? = nil

local STEP_CAPTIONS: { [string]: string } = {
	welcome = "Welcome to Food Freaks! Let's get started!",
	first_rolls = "Open the Mystery Fridge!",
	first_creature = "Equip parts on your creature!",
	first_raid = "Start a bot raid!",
}

local BACKDROP_TRANSPARENCY = 0.5
local ACCENT = Color3.fromRGB(255, 200, 40)
local PANEL_BG = Color3.fromRGB(30, 30, 40)
local QUEST_ROW_BG = Color3.fromRGB(45, 45, 60)
local CLAIM_READY = Color3.fromRGB(80, 200, 80)
local CLAIM_DISABLED = Color3.fromRGB(80, 80, 80)
local PROGRESS_BG = Color3.fromRGB(60, 60, 70)
local PROGRESS_FILL = Color3.fromRGB(60, 160, 255)
local TEXT_PRIMARY = Color3.fromRGB(255, 255, 255)
local TEXT_SECONDARY = Color3.fromRGB(180, 180, 200)
local ARROW_ASSET = "rbxassetid://6031091004"

local function pointAt(target: Instance?, caption: string?)
	if not overlayGui then
		return
	end

	if caption and captionLabel then
		local label = captionLabel :: TextLabel
		label.Text = caption
	end

	if not target then
		if arrowImage then
			local arrow = arrowImage :: ImageLabel
			arrow.Visible = false
		end
		return
	end

	if arrowImage and target:IsA("GuiObject") then
		local guiObj = target :: GuiObject
		local absPos = guiObj.AbsolutePosition
		local absSize = guiObj.AbsoluteSize
		local cx = absPos.X + absSize.X / 2
		local ty = absPos.Y - 52
		local arrow = arrowImage :: ImageLabel
		arrow.Position = UDim2.fromOffset(math.floor(cx - 24), math.floor(ty))
		arrow.Visible = true
	end
end

local function buildOverlay()
	if overlayGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	overlayGui = gui
	gui.Name = "OnboardingOverlay"
	gui.DisplayOrder = 100
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = playerGui

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	backdrop.BackgroundTransparency = BACKDROP_TRANSPARENCY
	backdrop.BorderSizePixel = 0
	backdrop.ZIndex = 1
	backdrop.Parent = gui

	local caption = Instance.new("TextLabel")
	caption.Name = "Caption"
	caption.Size = UDim2.new(0.6, 0, 0, 60)
	caption.Position = UDim2.new(0.2, 0, 0.32, 0)
	caption.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	caption.BackgroundTransparency = 0.15
	caption.BorderSizePixel = 0
	caption.Font = Enum.Font.GothamBold
	caption.TextSize = 24
	caption.TextColor3 = TEXT_PRIMARY
	caption.Text = ""
	caption.TextWrapped = true
	caption.ZIndex = 3
	caption.Parent = gui

	local captionCorner = Instance.new("UICorner")
	captionCorner.CornerRadius = UDim.new(0, 12)
	captionCorner.Parent = caption

	local captionPad = Instance.new("UIPadding")
	captionPad.PaddingLeft = UDim.new(0, 16)
	captionPad.PaddingRight = UDim.new(0, 16)
	captionPad.Parent = caption

	captionLabel = caption

	local arrow = Instance.new("ImageLabel")
	arrow.Name = "Arrow"
	arrow.Size = UDim2.fromOffset(48, 48)
	arrow.Position = UDim2.new(0.5, -24, 0.55, 0)
	arrow.BackgroundTransparency = 1
	arrow.Image = ARROW_ASSET
	arrow.ImageColor3 = ACCENT
	arrow.Visible = false
	arrow.ZIndex = 3
	arrow.Parent = gui
	arrowImage = arrow

	local begin = Instance.new("TextButton")
	begin.Name = "BeginButton"
	begin.Size = UDim2.fromOffset(200, 50)
	begin.Position = UDim2.new(0.5, 0, 0.60, 0)
	begin.AnchorPoint = Vector2.new(0.5, 0)
	begin.BackgroundColor3 = ACCENT
	begin.BorderSizePixel = 0
	begin.Font = Enum.Font.GothamBold
	begin.TextSize = 20
	begin.TextColor3 = Color3.fromRGB(30, 30, 30)
	begin.Text = "Let's Go!"
	begin.Visible = false
	begin.ZIndex = 4
	begin.Parent = gui
	beginButton = begin

	local beginCorner = Instance.new("UICorner")
	beginCorner.CornerRadius = UDim.new(0, 10)
	beginCorner.Parent = begin

	begin.Activated:Connect(function()
		deps.Net.fire(Constants.Remotes.OnboardingStep, "begin")
	end)

	local skip = Instance.new("TextButton")
	skip.Name = "SkipButton"
	skip.Size = UDim2.fromOffset(100, 36)
	skip.Position = UDim2.new(1, -16, 0, 16)
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
	skip.BorderSizePixel = 0
	skip.Font = Enum.Font.GothamMedium
	skip.TextSize = 16
	skip.TextColor3 = TEXT_SECONDARY
	skip.Text = "Skip"
	skip.ZIndex = 4
	skip.Parent = gui

	local skipCorner = Instance.new("UICorner")
	skipCorner.CornerRadius = UDim.new(0, 8)
	skipCorner.Parent = skip

	skip.Activated:Connect(function()
		deps.Net.fire(Constants.Remotes.OnboardingStep, "skip")
	end)
end

local function buildQuestRow(questId: string, def: { [string]: any }, quest: { p: number, c: boolean }): Frame
	local row = Instance.new("Frame")
	row.Name = questId
	row.Size = UDim2.new(1, 0, 0, 72)
	row.BackgroundColor3 = QUEST_ROW_BG
	row.BorderSizePixel = 0

	local rowCorner = Instance.new("UICorner")
	rowCorner.CornerRadius = UDim.new(0, 8)
	rowCorner.Parent = row

	local rowPad = Instance.new("UIPadding")
	rowPad.PaddingLeft = UDim.new(0, 10)
	rowPad.PaddingRight = UDim.new(0, 10)
	rowPad.PaddingTop = UDim.new(0, 6)
	rowPad.PaddingBottom = UDim.new(0, 6)
	rowPad.Parent = row

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "QuestName"
	nameLabel.Size = UDim2.new(0.65, 0, 0, 18)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamMedium
	nameLabel.TextSize = 14
	nameLabel.TextColor3 = TEXT_PRIMARY
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Text = def.displayName
	nameLabel.Parent = row

	local rewardLabel = Instance.new("TextLabel")
	rewardLabel.Name = "Reward"
	rewardLabel.Size = UDim2.new(0.35, 0, 0, 18)
	rewardLabel.Position = UDim2.new(0.65, 0, 0, 0)
	rewardLabel.BackgroundTransparency = 1
	rewardLabel.Font = Enum.Font.GothamMedium
	rewardLabel.TextSize = 13
	rewardLabel.TextColor3 = ACCENT
	rewardLabel.TextXAlignment = Enum.TextXAlignment.Right
	rewardLabel.Text = "+" .. tostring(def.reward)
	rewardLabel.Parent = row

	local goal: number = def.goal
	local progressBg = Instance.new("Frame")
	progressBg.Name = "ProgressBg"
	progressBg.Size = UDim2.new(1, -80, 0, 12)
	progressBg.Position = UDim2.fromOffset(0, 26)
	progressBg.BackgroundColor3 = PROGRESS_BG
	progressBg.BorderSizePixel = 0
	progressBg.Parent = row

	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(1, 0)
	bgCorner.Parent = progressBg

	local fraction = if goal > 0 then math.clamp(quest.p / goal, 0, 1) else 0
	local isComplete = quest.p >= goal
	local fillColor = if quest.c then CLAIM_DISABLED elseif isComplete then CLAIM_READY else PROGRESS_FILL

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(fraction, 0, 1, 0)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = progressBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill

	local progressText = Instance.new("TextLabel")
	progressText.Name = "ProgressText"
	progressText.Size = UDim2.fromOffset(70, 12)
	progressText.Position = UDim2.new(1, -70, 0, 26)
	progressText.BackgroundTransparency = 1
	progressText.Font = Enum.Font.Gotham
	progressText.TextSize = 12
	progressText.TextColor3 = TEXT_SECONDARY
	progressText.TextXAlignment = Enum.TextXAlignment.Right
	progressText.Text = tostring(quest.p) .. "/" .. tostring(goal)
	progressText.Parent = row

	local canClaim = isComplete and not quest.c
	local claimBtn = Instance.new("TextButton")
	claimBtn.Name = "ClaimBtn"
	claimBtn.Size = UDim2.new(1, 0, 0, 22)
	claimBtn.Position = UDim2.fromOffset(0, 44)
	claimBtn.BackgroundColor3 = if canClaim then CLAIM_READY else CLAIM_DISABLED
	claimBtn.BorderSizePixel = 0
	claimBtn.Font = Enum.Font.GothamBold
	claimBtn.TextSize = 13
	claimBtn.TextColor3 = if canClaim then TEXT_PRIMARY else TEXT_SECONDARY
	claimBtn.Text = if quest.c then "Claimed" elseif canClaim then "Claim!" else "In Progress"
	claimBtn.AutoButtonColor = canClaim
	claimBtn.Parent = row

	local claimCorner = Instance.new("UICorner")
	claimCorner.CornerRadius = UDim.new(0, 6)
	claimCorner.Parent = claimBtn

	if canClaim then
		claimBtn.Activated:Connect(function()
			deps.Net.fire(Constants.Remotes.ClaimQuest, questId)
		end)
	end

	return row
end

local function buildQuestPanel()
	if questGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	questGui = gui
	gui.Name = "QuestPanel"
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromOffset(320, 400)
	panel.Position = UDim2.new(1, -16, 0.5, 0)
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.BackgroundColor3 = PANEL_BG
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	questPanel = panel

	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 12)
	panelCorner.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0, 40)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 20
	title.TextColor3 = ACCENT
	title.Text = "Daily Quests"
	title.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "QuestList"
	scroll.Size = UDim2.new(1, -16, 1, -48)
	scroll.Position = UDim2.fromOffset(8, 44)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = TEXT_SECONDARY
	scroll.CanvasSize = UDim2.fromScale(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = panel
	questListFrame = scroll

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.Name
	layout.Padding = UDim.new(0, 6)
	layout.Parent = scroll

	local toggle = Instance.new("TextButton")
	toggle.Name = "QuestToggle"
	toggle.Size = UDim2.fromOffset(110, 36)
	toggle.Position = UDim2.new(1, -16, 0, 16)
	toggle.AnchorPoint = Vector2.new(1, 0)
	toggle.BackgroundColor3 = ACCENT
	toggle.BorderSizePixel = 0
	toggle.Font = Enum.Font.GothamBold
	toggle.TextSize = 15
	toggle.TextColor3 = Color3.fromRGB(30, 30, 30)
	toggle.Text = "Quests"
	toggle.ZIndex = 2
	toggle.Parent = gui

	local toggleCorner = Instance.new("UICorner")
	toggleCorner.CornerRadius = UDim.new(0, 8)
	toggleCorner.Parent = toggle

	toggle.Activated:Connect(function()
		if questPanel then
			local panel = questPanel :: Frame
			panel.Visible = not panel.Visible
		end
	end)
end

local function refreshQuestList()
	local list = questListFrame
	if not list then
		return
	end

	local scroll = list :: ScrollingFrame
	for _, child in scroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for questId, quest in questData do
		local def = (QuestDefinitions :: any)[questId]
		if def then
			local row = buildQuestRow(questId, def, quest)
			row.Parent = list
		end
	end
end

local function showStep(stepId: string)
	buildOverlay()

	if overlayGui then
		local gui = overlayGui :: ScreenGui
		gui.Enabled = true
	end

	local caption = STEP_CAPTIONS[stepId] or ""
	if captionLabel then
		local label = captionLabel :: TextLabel
		label.Text = caption
	end

	if beginButton then
		local begin = beginButton :: TextButton
		begin.Visible = (stepId == "welcome")
	end

	if arrowImage then
		local arrow = arrowImage :: ImageLabel
		arrow.Visible = (stepId ~= "welcome")
	end
end

local function hideOverlay()
	if overlayGui then
		local gui = overlayGui :: ScreenGui
		gui.Enabled = false
	end
end

local function onOnboardingState(payload: any)
	if payload == nil then
		hideOverlay()
		if questPanel then
			local panel = questPanel :: Frame
			panel.Visible = true
		end
		return
	end

	if typeof(payload) == "table" and payload.stepId then
		showStep(payload.stepId)
	end
end

local function onQuestUpdated(data: any)
	if typeof(data) ~= "table" then
		return
	end
	questData = data :: any
	refreshQuestList()
end

function OnboardingController.init(initDeps: { [string]: any })
	deps = initDeps
end

function OnboardingController.start()
	buildQuestPanel()

	deps.Net.on(Constants.Remotes.OnboardingState, onOnboardingState)
	deps.Net.on(Constants.Remotes.QuestUpdated, onQuestUpdated)
end

OnboardingController.pointAt = pointAt

return OnboardingController
