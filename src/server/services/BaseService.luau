--!strict
local Players = game:GetService("Players")

local BaseService = {}

local deps: { [string]: any } = nil :: any

local plotAssignments: { [number]: string } = {}
local plotOwners: { [string]: number } = {}
local plotLocked: { [string]: boolean } = {}

local NUM_PLOTS = 8

local function getPlotModel(plotId: string): Model?
	if deps.WorldBuilder and deps.WorldBuilder.getPlotModel then
		return deps.WorldBuilder.getPlotModel(plotId)
	end
	return nil
end

local function updateOwnerSign(plotId: string, text: string)
	local model = getPlotModel(plotId)
	if not model then
		return
	end
	local sign = model:FindFirstChild("OwnerSign")
	if not sign then
		return
	end
	local gui = sign:FindFirstChild("SignGui")
	if not gui then
		return
	end
	local label = gui:FindFirstChild("OwnerLabel")
	if label and label:IsA("TextLabel") then
		(label :: TextLabel).Text = text
	end
end

local function getLowestFreePlot(): string?
	for i = 1, NUM_PLOTS do
		local plotId = "Plot" .. tostring(i)
		if not plotOwners[plotId] then
			return plotId
		end
	end
	return nil
end

function BaseService.init(initDeps: { [string]: any })
	deps = initDeps
end

function BaseService.start()
end

function BaseService.onPlayerAdded(player: Player)
	local plotId = getLowestFreePlot()
	if not plotId then
		warn("[BaseService] No free plots for " .. player.Name)
		return
	end

	plotAssignments[player.UserId] = plotId
	plotOwners[plotId] = player.UserId
	updateOwnerSign(plotId, player.DisplayName .. "'s Kitchen")

	local model = getPlotModel(plotId)
	if model then
		local floor = model:FindFirstChild("Floor")
		if floor and floor:IsA("BasePart") then
			local spawnCFrame = (floor :: BasePart).CFrame + Vector3.new(0, 3, 0)

			local function teleportCharacter(character: Model)
				task.defer(function()
					local humanoidRoot = character:FindFirstChild("HumanoidRootPart")
					if humanoidRoot and humanoidRoot:IsA("BasePart") then
						(humanoidRoot :: BasePart).CFrame = spawnCFrame
					end
				end)
			end

			if player.Character then
				teleportCharacter(player.Character)
			end
			player.CharacterAdded:Connect(teleportCharacter)
		end
	end
end

function BaseService.onPlayerRemoved(player: Player)
	local plotId = plotAssignments[player.UserId]
	if not plotId then
		return
	end

	plotAssignments[player.UserId] = nil
	plotOwners[plotId] = nil
	plotLocked[plotId] = nil
	updateOwnerSign(plotId, "Available")
end

function BaseService.getPlot(player: Player): string?
	return plotAssignments[player.UserId]
end

function BaseService.getOwner(plotId: string): Player?
	local userId = plotOwners[plotId]
	if not userId then
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

function BaseService.isLocked(plotId: string): boolean
	return plotLocked[plotId] == true
end

function BaseService.setLocked(plotId: string, locked: boolean)
	plotLocked[plotId] = locked
end

function BaseService.updatePantryHp(plotId: string, vaultLevel: number)
	local model = getPlotModel(plotId)
	if not model then
		return
	end
	local pantry = model:FindFirstChild("Pantry")
	if not pantry then
		return
	end
	local maxHp = 600 * vaultLevel
	pantry:SetAttribute("MaxHp", maxHp)
	pantry:SetAttribute("Hp", maxHp)
end

return BaseService
