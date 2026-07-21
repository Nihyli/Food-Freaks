--!strict
-- TODO(WP-03)
local Net = {}

local profileLoadedCallbacks: { (any) -> () } = {}
local profileLoaded = false

function Net.init(deps: { [string]: any })
end

function Net.start()
end

function Net.onceProfileLoaded(callback: (any) -> ())
	if profileLoaded then
		task.spawn(callback, nil)
	else
		table.insert(profileLoadedCallbacks, callback)
	end
end

function Net._fireProfileLoaded(data: any)
	profileLoaded = true
	for _, callback in profileLoadedCallbacks do
		task.spawn(callback, data)
	end
	table.clear(profileLoadedCallbacks)
end

return Net
