--!strict
-- Cores e nomes das raridades, para as telas.

local Rarity = {}

Rarity.Colors = {
	Comum = Color3.fromRGB(200, 200, 200),
	Raro = Color3.fromRGB(70, 150, 255),
	Epico = Color3.fromRGB(180, 90, 255),
	Lendario = Color3.fromRGB(255, 170, 40),
	Mitico = Color3.fromRGB(255, 60, 110),
} :: { [string]: Color3 }

Rarity.Names = {
	Comum = "Comum",
	Raro = "Raro",
	Epico = "Épico",
	Lendario = "Lendário",
	Mitico = "Mítico",
} :: { [string]: string }

function Rarity.Color(rarity: string?): Color3
	return Rarity.Colors[rarity or ""] or Rarity.Colors.Comum
end

function Rarity.Name(rarity: string?): string
	return Rarity.Names[rarity or ""] or (rarity or "?")
end

return Rarity
