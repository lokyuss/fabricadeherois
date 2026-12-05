--!strict
-- Nome e raridade dos heróis que o cliente já viu (pelo resultado de fusão ou anúncio).
-- O cliente não tem a lista de heróis (ela é secreta, fica no servidor), então guarda
-- o que o servidor contou. Sem informação, mostra o id com espaços ("TitaMagnetico" -> "Tita Magnetico").

type Info = { name: string, rarity: string? }

local HeroInfo = {}

local known: { [string]: Info } = {}

function HeroInfo.Remember(id: string, name: string, rarity: string?)
	known[id] = { name = name, rarity = rarity }
end

function HeroInfo.GetName(id: string): string
	local info = known[id]
	if info then
		return info.name
	end
	return (id:gsub("(%l)(%u)", "%1 %2"))
end

function HeroInfo.GetRarity(id: string): string?
	local info = known[id]
	return if info then info.rarity else nil
end

return HeroInfo
