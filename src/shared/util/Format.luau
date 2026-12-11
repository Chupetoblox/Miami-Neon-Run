--!strict
-- Textos de números para la UI.

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T" }

-- 950 -> "950", 12500 -> "12.5K".
function Format.short(value: number): string
	local amount = math.floor(value)
	local index = 1
	local scaled = amount
	while scaled >= 1000 and index < #SUFFIXES do
		scaled /= 1000
		index += 1
	end
	if index == 1 then
		return tostring(amount)
	end
	local text = string.format("%.1f", math.floor(scaled * 10) / 10)
	return (string.gsub(text, "%.0$", "")) .. SUFFIXES[index]
end

function Format.cash(value: number): string
	return "$" .. Format.short(value)
end

function Format.clock(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

return Format
