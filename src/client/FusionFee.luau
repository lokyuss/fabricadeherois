--!strict
-- Taxa de fusão, com a mesma regra do FusionService (branch fusao do Davyd):
-- depende só dos ingredientes, nunca do resultado, para não denunciar se a combinação existe.
--   poder base -> preço dele na loja x Config.PowerFeeFraction (arredondado para cima)
--   herói      -> Config.FusionFee da raridade do herói
-- No cliente serve para mostrar a taxa antes de fundir. Quem cobra de verdade é o servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Powers = require(ReplicatedStorage.Shared.data.Powers)

-- Enquanto o Config do Davyd não tiver PowerFeeFraction no main, usa o valor combinado (0,5).
local DEFAULT_POWER_FEE_FRACTION = 0.5

local FusionFee = {}

-- nil se não der para saber (herói de raridade desconhecida, ou id que não existe).
function FusionFee.For(ingredients: { string }, rarityOf: (heroId: string) -> string?): number?
	local fraction = (Config :: any).PowerFeeFraction or DEFAULT_POWER_FEE_FRACTION
	local fees = Config.FusionFee :: { [string]: number }
	local total = 0
	for _, id in ingredients do
		local power = Powers[id]
		if power then
			total += math.ceil(power.price * fraction)
		else
			local rarity = rarityOf(id)
			local fee = if rarity then fees[rarity] else nil
			if fee == nil then
				return nil
			end
			total += fee
		end
	end
	return total
end

return FusionFee
