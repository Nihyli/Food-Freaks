--!strict
local TableUtil = {}

function TableUtil.deepCopy<T>(t: T): T
	if typeof(t) ~= "table" then
		return t
	end
	local copy = {} :: any
	for k, v in t :: any do
		copy[TableUtil.deepCopy(k)] = TableUtil.deepCopy(v)
	end
	return copy :: T
end

function TableUtil.reconcile(target: { [string]: any }, template: { [string]: any }): { [string]: any }
	for key, templateValue in template do
		if target[key] == nil then
			if typeof(templateValue) == "table" then
				target[key] = TableUtil.deepCopy(templateValue)
			else
				target[key] = templateValue
			end
		elseif typeof(target[key]) == "table" and typeof(templateValue) == "table" then
			TableUtil.reconcile(target[key], templateValue)
		end
	end
	return target
end

function TableUtil.keys(t: { [any]: any }): { any }
	local result = {}
	for k in t do
		table.insert(result, k)
	end
	return result
end

function TableUtil.count(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

return TableUtil
