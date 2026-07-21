--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local EffectsController = {}

local FONT = Enum.Font.GothamBold
local POOL_SIZE = 40
local DAMAGE_RISE = 3
local DAMAGE_DURATION = 0.8
local SHAKE_INTENSITY = 0.3
local SHAKE_DURATION = 0.25

local deps: { [string]: any } = {}
local damagePool: { BillboardGui } = {}
local poolIndex = 1

local function findModelForId(targetId: string): Model?
	for _, child in workspace:GetChildren() do
		if child:IsA("Model") and (child.Name == targetId or child:GetAttribute("CombatantId") == targetId) then
			return child
		end
	end
	return nil
end

local function getAdorneePart(model: Model): BasePart?
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return model.PrimaryPart
end

local function createPooledBillboard(): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "DamageNumber"
	bb.Size = UDim2.new(0, 80, 0, 40)
	bb.StudsOffset = Vector3.new(0, 2, 0)
	bb.AlwaysOnTop = true
	bb.Enabled = false

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = ""
	label.Parent = bb

	return bb
end

local function showDamageNumber(targetId: string, amount: number, crit: boolean)
	local model = findModelForId(targetId)
	local part = if model then getAdorneePart(model) else nil
	if not part then
		return
	end

	local bb = damagePool[poolIndex]
	poolIndex = (poolIndex % POOL_SIZE) + 1

	bb.Adornee = part
	bb.StudsOffset = Vector3.new(math.random(-1, 1) * 0.5, 2, 0)
	bb.Enabled = true
	bb.Size = if crit then UDim2.new(0, 110, 0, 55) else UDim2.new(0, 80, 0, 40)

	local label = bb:FindFirstChild("Label") :: TextLabel
	label.Text = if crit then tostring(math.floor(amount)) .. "!" else tostring(math.floor(amount))
	label.TextColor3 = if crit then Color3.fromRGB(255, 60, 60) else Color3.fromRGB(255, 220, 80)
	label.TextTransparency = 0

	local startOffset = bb.StudsOffset
	local endOffset = startOffset + Vector3.new(0, DAMAGE_RISE, 0)

	task.spawn(function()
		local elapsed = 0
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function(dt: number)
			elapsed += dt
			local alpha = math.clamp(elapsed / DAMAGE_DURATION, 0, 1)
			bb.StudsOffset = startOffset:Lerp(endOffset, alpha)
			label.TextTransparency = alpha
			if alpha >= 1 then
				conn:Disconnect()
				bb.Enabled = false
				bb.Adornee = nil
			end
		end)
	end)
end

local function showDeathBurst(targetId: string)
	local model = findModelForId(targetId)
	local part = if model then getAdorneePart(model) else nil
	if not part then
		return
	end

	local attachment = Instance.new("Attachment")
	attachment.Parent = part

	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Speed = NumberRange.new(5, 12)
	emitter.Lifetime = NumberRange.new(0.3, 0.6)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 100, 50), Color3.fromRGB(255, 200, 50))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	emitter.Parent = attachment

	emitter:Emit(15)

	task.delay(1, function()
		attachment:Destroy()
	end)
end

local function showStatusIcon(targetId: string, statusKind: string, duration: number)
	local model = findModelForId(targetId)
	local part = if model then getAdorneePart(model) else nil
	if not part then
		return
	end

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 30, 0, 30)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.AlwaysOnTop = true
	bb.Adornee = part
	bb.Parent = part

	local statusColors: { [string]: Color3 } = {
		burn = Color3.fromRGB(255, 80, 30),
		slow = Color3.fromRGB(100, 180, 255),
		weaken = Color3.fromRGB(180, 80, 220),
		heal = Color3.fromRGB(80, 220, 80),
		haste = Color3.fromRGB(255, 220, 50),
		shieldSelf = Color3.fromRGB(100, 160, 255),
	}

	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundColor3 = statusColors[statusKind] or Color3.fromRGB(150, 150, 150)
	icon.BackgroundTransparency = 0.3
	icon.Font = FONT
	icon.TextScaled = true
	icon.TextColor3 = Color3.new(1, 1, 1)
	icon.Text = string.upper(string.sub(statusKind, 1, 1))
	icon.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = icon

	task.delay(duration, function()
		bb:Destroy()
	end)
end

local function doCameraShake()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	task.spawn(function()
		local elapsed = 0
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function(dt: number)
			elapsed += dt
			if elapsed >= SHAKE_DURATION then
				conn:Disconnect()
				return
			end
			local decay = 1 - (elapsed / SHAKE_DURATION)
			local offsetX = (math.random() - 0.5) * 2 * SHAKE_INTENSITY * decay
			local offsetY = (math.random() - 0.5) * 2 * SHAKE_INTENSITY * decay
			camera.CFrame = camera.CFrame * CFrame.new(offsetX, offsetY, 0)
		end)
	end)
end

function EffectsController.spawnRevealParticles(parent: BasePart, color: Color3)
	local attachment = Instance.new("Attachment")
	attachment.Parent = parent

	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Speed = NumberRange.new(3, 8)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	emitter.Parent = attachment

	emitter:Emit(20)

	task.delay(1.5, function()
		attachment:Destroy()
	end)
end

function EffectsController.init(initDeps: { [string]: any })
	deps = initDeps

	for _ = 1, POOL_SIZE do
		table.insert(damagePool, createPooledBillboard())
	end
end

function EffectsController.start()
	deps.Net.on(Constants.Remotes.CombatEvents, function(events: any)
		if not events then
			return
		end
		for _, event in events do
			if event.kind == "damage" then
				showDamageNumber(event.targetId, event.amount, event.crit or false)
				if event.crit and deps.AudioController then
					pcall(deps.AudioController.play, "crit")
				elseif deps.AudioController then
					pcall(deps.AudioController.play, "hit")
				end
			elseif event.kind == "death" then
				showDeathBurst(event.targetId)
				if deps.AudioController then
					pcall(deps.AudioController.play, "death")
				end
			elseif event.kind == "status" then
				showStatusIcon(event.targetId, event.statusKind, event.duration or 3)
			elseif event.kind == "objective" then
				doCameraShake()
			end
		end
	end)
end

return EffectsController
