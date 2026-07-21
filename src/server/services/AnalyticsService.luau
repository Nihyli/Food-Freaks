--!strict
local HttpService = game:GetService("HttpService")
local RobloxAnalytics = game:GetService("AnalyticsService")

local AnalyticsService = {}

local BUFFER_MAX = 1000
local buffer: { { timestamp: number, userId: number, playerName: string, event: string, props: { [string]: any } } } = {}

local deps: { [string]: any } = {}

function AnalyticsService.init(injectedDeps: { [string]: any })
	deps = injectedDeps
end

function AnalyticsService.start()
end

function AnalyticsService.track(player: Player, event: string, props: { [string]: any }?)
	local resolvedProps = props or {}

	local entry = {
		timestamp = os.time(),
		userId = player.UserId,
		playerName = player.Name,
		event = event,
		props = resolvedProps,
	}

	if #buffer >= BUFFER_MAX then
		table.remove(buffer, 1)
	end
	table.insert(buffer, entry)

	print("[FF_ANALYTICS] " .. HttpService:JSONEncode(entry))

	pcall(function()
		(RobloxAnalytics :: any):FireCustomEvent(player, event, resolvedProps)
	end)
end

function AnalyticsService.getBuffer(): any
	return buffer
end

return AnalyticsService
