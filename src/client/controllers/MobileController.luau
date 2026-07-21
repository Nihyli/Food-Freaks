--!strict
local UserInputService = game:GetService("UserInputService")

local MobileController = {}

local MOBILE_SCALE = 1.25
local deps: { [string]: any } = {}

local function scaleButton(btn: GuiObject)
	local size = btn.Size
	btn.Size = UDim2.new(
		size.X.Scale * MOBILE_SCALE,
		math.floor(size.X.Offset * MOBILE_SCALE),
		size.Y.Scale * MOBILE_SCALE,
		math.floor(size.Y.Offset * MOBILE_SCALE)
	)
end

local function hideKeyboardHints(root: Instance)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("TextLabel") and descendant.Name == "KeyboardHint" then
			descendant.Visible = false
		end
	end
end

function MobileController.isMobile(): boolean
	return UserInputService.TouchEnabled
end

function MobileController.init(initDeps: { [string]: any })
	deps = initDeps
end

function MobileController.start()
	if not UserInputService.TouchEnabled then
		return
	end

	-- Scale up HUD buttons
	local hudLayer = deps.UIController.getLayer("HudLayer")
	local buttonBar = hudLayer:FindFirstChild("ButtonBar")
	if buttonBar then
		for _, child in buttonBar:GetChildren() do
			if child:IsA("TextButton") then
				scaleButton(child)
			end
		end
	end

	-- Scale up currency chips
	local currencyBar = hudLayer:FindFirstChild("CurrencyBar")
	if currencyBar then
		for _, child in currencyBar:GetChildren() do
			if child:IsA("Frame") then
				scaleButton(child)
			end
		end
	end

	-- Move squad command buttons above thumb zone
	local commandBar = hudLayer:FindFirstChild("SquadCommands")
	if commandBar then
		commandBar.Position = UDim2.new(0.5, 0, 1, -130)
	end

	-- Hide keyboard hint labels throughout the UI
	hideKeyboardHints(hudLayer)

	local panelLayer = deps.UIController.getLayer("PanelLayer")
	if panelLayer then
		hideKeyboardHints(panelLayer)
	end
end

return MobileController
