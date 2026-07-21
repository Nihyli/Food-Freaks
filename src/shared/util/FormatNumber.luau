--!strict
local FormatNumber = {}

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi" }

function FormatNumber.abbreviate(n: number): string
	if n < 0 then
		return "-" .. FormatNumber.abbreviate(-n)
	end

	if n < 1000 then
		return tostring(math.floor(n))
	end

	local tier = math.floor(math.log10(n) / 3)
	if tier > #SUFFIXES then
		tier = #SUFFIXES
	end

	local divisor = 10 ^ (tier * 3)
	local value = n / divisor
	local formatted = string.format("%.1f", value)

	if string.sub(formatted, -1) == "0" and string.find(formatted, "%.") then
		formatted = string.format("%.0f", value)
	end

	return formatted .. SUFFIXES[tier]
end

function FormatNumber.commaFormat(n: number): string
	local negative = n < 0
	local str = tostring(math.floor(math.abs(n)))
	local result = ""

	local len = #str
	for i = 1, len do
		result ..= string.sub(str, i, i)
		local remaining = len - i
		if remaining > 0 and remaining % 3 == 0 then
			result ..= ","
		end
	end

	if negative then
		return "-" .. result
	end
	return result
end

return FormatNumber
