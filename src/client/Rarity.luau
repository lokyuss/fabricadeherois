--!strict
-- Cores e nomes das raridades (identidade visual aprovada).

local Rarity = {}

Rarity.Colors = {
	Comum = Color3.fromHex("#9AA6C8"),
	Raro = Color3.fromHex("#3D8BFF"),
	Epico = Color3.fromHex("#B05CFF"),
	Lendario = Color3.fromHex("#FFC83D"),
	Mitico = Color3.fromHex("#FF3D6E"),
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
