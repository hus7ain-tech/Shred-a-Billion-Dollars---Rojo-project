--!strict
local FormatNumber = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

-- 1234567 -> "1.23M" (three significant digits)
function FormatNumber.Abbreviate(value: number): string
	local n = math.abs(value)
	local index = 1
	while n >= 999.5 and index < #SUFFIXES do
		n /= 1000
		index += 1
	end
	local body: string
	if index == 1 then
		body = string.format("%d", math.floor(n + 0.5))
	elseif n >= 99.95 then
		body = string.format("%.0f", n)
	elseif n >= 9.995 then
		body = string.format("%.1f", n)
	else
		body = string.format("%.2f", n)
	end
	return (if value < 0 then "-" else "") .. body .. SUFFIXES[index]
end

function FormatNumber.Money(value: number): string
	return "$" .. FormatNumber.Abbreviate(value)
end

-- 1000000000 -> "1,000,000,000"
function FormatNumber.Commas(value: number): string
	local digits = string.format("%.0f", math.floor(math.max(value, 0)))
	local grouped = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if grouped:sub(1, 1) == "," then
		grouped = grouped:sub(2)
	end
	return grouped
end

-- 95 -> "1:35"
function FormatNumber.Time(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return FormatNumber
