--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local SquadCommandController = {}

local ORANGE = Color3.fromRGB(255, 140, 50)
local RED = Color3.fromRGB(220, 50, 50)
local CREAM = Color3.fromRGB(255, 245, 230)
local GREEN = Color3.fromRGB(80, 200, 80)
local FONT = Enum.Font.GothamBold
local CORNER = UDim.new(0, 10)

local deps: { [string]: any } = {}
local commandBar: Frame = nil :: any
local commandButtons: { [string]: TextButton } = {}
local cooldownOverlays: { [string]: Frame } = {}
local cooldownLabels: { [string]: TextLabel } = {}
local tickConn: RBXScriptConnection? = nil
local commandReadyAt: { [string]: number } = {}

local COMMANDS = {
	{ id = "Focus", color = Color3.fromRGB(60, 140, 255) },
	{ id = "Rally", color = GREEN },
	{ id = "Retreat", color = ORANGE },
}

local function addCorner(parent: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = CORNER
	c.Parent = parent
end

local function updateCooldowns()
	local now = deps.UIController.serverNow()
	for _, cmd in COMMANDS do
		local readyAt = commandReadyAt[cmd.id] or 0
		local remaining = readyAt - now
		local btn = commandButtons[cmd.id]
		local overlay = cooldownOverlays[cmd.id]
		local lbl = cooldownLabels[cmd.id]

		if remaining > 0 then
			btn.Active = false
			btn.BackgroundColor3 = Color3.fromRGB(100, 90, 80)
			overlay.Visible = true
			overlay.Size = UDim2.new(1, 0, math.clamp(remaining / 10, 0, 1), 0)
			lbl.Text = tostring(math.ceil(remaining))
		else
			btn.Active = true
			btn.BackgroundColor3 = cmd.color
			overlay.Visible = false
			lbl.Text = cmd.id
		end
	end
end

function SquadCommandController.fireCommand(commandId: string, targetId: string?)
	deps.Net.fire(Constants.Remotes.SquadCommand, commandId, targetId)
end

function SquadCommandController.init(initDeps: { [string]: any })
	deps = initDeps
	local hudLayer = deps.UIController.getLayer("HudLayer")

	commandBar = Instance.new("Frame")
	commandBar.Name = "SquadCommands"
	commandBar.Size = UDim2.new(0, 310, 0, 55)
	commandBar.Position = UDim2.new(0.5, 0, 1, -70)
	commandBar.AnchorPoint = Vector2.new(0.5, 1)
	commandBar.BackgroundTransparency = 1
	commandBar.Visible = false
	commandBar.Parent = hudLayer

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = commandBar

	for _, cmd in COMMANDS do
		local btn = Instance.new("TextButton")
		btn.Name = cmd.id
		btn.Size = UDim2.new(0, 95, 0, 55)
		btn.BackgroundColor3 = cmd.color
		btn.Font = FONT
		btn.TextScaled = true
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Text = cmd.id
		btn.BorderSizePixel = 0
		btn.ClipsDescendants = true
		btn.Parent = commandBar
		addCorner(btn)

		local sc = Instance.new("UITextSizeConstraint")
		sc.MinTextSize = 12
		sc.MaxTextSize = 18
		sc.Parent = btn

		-- Cooldown overlay (fills from bottom up)
		local cdOverlay = Instance.new("Frame")
		cdOverlay.Size = UDim2.fromScale(1, 0)
		cdOverlay.Position = UDim2.fromScale(0, 1)
		cdOverlay.AnchorPoint = Vector2.new(0, 1)
		cdOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
		cdOverlay.BackgroundTransparency = 0.5
		cdOverlay.BorderSizePixel = 0
		cdOverlay.Visible = false
		cdOverlay.Parent = btn

		-- Cooldown text label (on top of overlay)
		local cdLabel = Instance.new("TextLabel")
		cdLabel.Size = UDim2.fromScale(1, 1)
		cdLabel.BackgroundTransparency = 1
		cdLabel.Font = FONT
		cdLabel.TextScaled = true
		cdLabel.TextColor3 = Color3.new(1, 1, 1)
		cdLabel.Text = cmd.id
		cdLabel.ZIndex = 2
		cdLabel.Parent = btn

		local cdSc = Instance.new("UITextSizeConstraint")
		cdSc.MinTextSize = 12
		cdSc.MaxTextSize = 18
		cdSc.Parent = cdLabel

		commandButtons[cmd.id] = btn
		cooldownOverlays[cmd.id] = cdOverlay
		cooldownLabels[cmd.id] = cdLabel

		btn.Activated:Connect(function()
			if cmd.id == "Focus" then
				deps.RaidHudController.enterPickMode(function(targetId: string)
					SquadCommandController.fireCommand("Focus", targetId)
				end)
			else
				SquadCommandController.fireCommand(cmd.id)
			end
		end)
	end
end

function SquadCommandController.start()
	deps.Net.on(Constants.Remotes.RaidStateChanged, function(data: any)
		if not data then
			commandBar.Visible = false
			if tickConn then
				tickConn:Disconnect()
				tickConn = nil
			end
			return
		end

		if data.phase == "Active" then
			commandBar.Visible = true
			if data.commands then
				commandReadyAt = data.commands
			end
			if not tickConn then
				tickConn = RunService.Heartbeat:Connect(updateCooldowns)
			end
		else
			commandBar.Visible = false
			if tickConn then
				tickConn:Disconnect()
				tickConn = nil
			end
		end
	end)
end

return SquadCommandController
