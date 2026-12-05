--!strict
-- Formatação de números para as telas (1234567 -> "1.234.567").

local Format = {}

function Format.Number(value: number): string
	local whole = math.floor(value)
	local digits = string.format("%d", math.abs(whole))
	local grouped = digits:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if grouped:sub(1, 1) == "." then
		grouped = grouped:sub(2)
	end
	return (if whole < 0 then "-" else "") .. grouped
end

return Format
