--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local Signal = require(Shared:WaitForChild("util"):WaitForChild("Signal"))

local UIController = {}

local CORNER = UDim.new(0, 10)
local FONT = Enum.Font.GothamBold

local deps: { [string]: any } = {}
local screenGui: ScreenGui = nil :: any
local layers: { [string]: Frame } = {}
local panels: { [string]: Frame } = {}
local currentPanel: string? = nil
local panelChanged: any = nil
local notifyQueue: { { kind: string, message: string } } = {}
local notifying = false
local notificationContainer: Frame = nil :: any

local function createLayer(name: string, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.ZIndex = zIndex
	frame.Parent = screenGui
	layers[name] = frame
	return frame
end

local function processNotifyQueue()
	if notifying or #notifyQueue == 0 then
		return
	end
	notifying = true
	local item = table.remove(notifyQueue, 1) :: { kind: string, message: string }
	local colorMap: { [string]: Color3 } = {
		info = Color3.fromRGB(60, 140, 255),
		success = Color3.fromRGB(60, 200, 80),
		error = Color3.fromRGB(220, 60, 60),
	}

	local toast = Instance.new("Frame")
	toast.Size = UDim2.new(0.6, 0, 0, 44)
	toast.Position = UDim2.new(0.2, 0, 0, -50)
	toast.BackgroundColor3 = colorMap[item.kind] or colorMap.info
	toast.BorderSizePixel = 0
	toast.Parent = notificationContainer

	local corner = Instance.new("UICorner")
	corner.CornerRadius = CORNER
	corner.Parent = toast

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -20, 1, 0)
	label.Position = UDim2.new(0, 10, 0, 0)
	label.BackgroundTransparency = 1
	label.Text = item.message
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = FONT
	label.TextScaled = true
	label.Parent = toast

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 12
	constraint.MaxTextSize = 22
	constraint.Parent = label

	local tweenIn = TweenService:Create(
		toast,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.2, 0, 0, 8) }
	)
	tweenIn:Play()
	tweenIn.Completed:Wait()
	task.wait(2.5)
	local tweenOut = TweenService:Create(
		toast,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.new(0.2, 0, 0, -50) }
	)
	tweenOut:Play()
	tweenOut.Completed:Wait()
	toast:Destroy()
	notifying = false
	processNotifyQueue()
end

function UIController.getLayer(name: string): Frame
	return layers[name]
end

function UIController.registerPanel(panelId: string, frame: Frame)
	panels[panelId] = frame
	frame.Visible = false
end

function UIController.open(panelId: string)
	for id, panel in panels do
		panel.Visible = (id == panelId)
	end
	currentPanel = panelId
	if panelChanged then
		panelChanged:Fire(panelId)
	end
end

function UIController.close()
	for _, panel in panels do
		panel.Visible = false
	end
	currentPanel = nil
	if panelChanged then
		panelChanged:Fire("")
	end
end

function UIController.isOpen(panelId: string): boolean
	return currentPanel == panelId
end

function UIController.onPanelChanged(): any
	return panelChanged
end

function UIController.serverNow(): number
	return workspace:GetServerTimeNow()
end

function UIController.notify(kind: string, message: string)
	table.insert(notifyQueue, { kind = kind, message = message })
	task.spawn(processNotifyQueue)
end

function UIController.init(initDeps: { [string]: any })
	deps = initDeps
	panelChanged = Signal.new()

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FoodFreaksUI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	createLayer("HudLayer", 1)
	createLayer("PanelLayer", 10)
	createLayer("OverlayLayer", 100)

	notificationContainer = Instance.new("Frame")
	notificationContainer.Name = "Notifications"
	notificationContainer.Size = UDim2.fromScale(1, 0.15)
	notificationContainer.BackgroundTransparency = 1
	notificationContainer.Parent = layers.OverlayLayer
end

function UIController.start()
	deps.Net.on(Constants.Remotes.Notify, function(kind: string, message: string)
		UIController.notify(kind, message)
	end)
end

return UIController
