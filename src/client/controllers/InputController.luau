--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local InputController = {}

local deps: { [string]: any } = {}

local BINDINGS: { { key: Enum.KeyCode, action: string } } = {
	{ key = Enum.KeyCode.B, action = "builder" },
	{ key = Enum.KeyCode.R, action = "raid" },
	{ key = Enum.KeyCode.Q, action = "quests" },
}

local SQUAD_BINDINGS: { { key: Enum.KeyCode, commandId: string } } = {
	{ key = Enum.KeyCode.One, commandId = "Focus" },
	{ key = Enum.KeyCode.Two, commandId = "Rally" },
	{ key = Enum.KeyCode.Three, commandId = "Retreat" },
}

function InputController.init(initDeps: { [string]: any })
	deps = initDeps
end

function InputController.start()
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		for _, binding in BINDINGS do
			if input.KeyCode == binding.key then
				if deps.UIController.isOpen(binding.action) then
					deps.UIController.close()
				else
					deps.UIController.open(binding.action)
					if binding.action == "raid" then
						deps.Net.fire(Constants.Remotes.RequestTargets)
					end
				end
				return
			end
		end

		if deps.RaidHudController.isInRaid() then
			for _, sb in SQUAD_BINDINGS do
				if input.KeyCode == sb.key then
					if sb.commandId == "Focus" then
						deps.RaidHudController.enterPickMode(function(targetId: string)
							deps.SquadCommandController.fireCommand("Focus", targetId)
						end)
					else
						deps.SquadCommandController.fireCommand(sb.commandId)
					end
					return
				end
			end
		end
	end)
end

return InputController
