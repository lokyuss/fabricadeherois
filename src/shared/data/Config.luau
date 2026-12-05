--!strict
-- Números de balanceamento do jogo. Valores iniciais do plano: ajuste depois dos testes.

local Config = {}

-- Farm
Config.BaseEnergyPerTrain = 1 -- Energia por clique, antes dos multiplicadores
Config.MaxRequestsPerSecond = 10 -- limite de pedidos por jogador (anti-trapaça)

-- Multiplicador de cada raridade enquanto o herói está equipado
Config.RarityMultiplier = {
	Comum = 1.5,
	Raro = 3,
	Epico = 6,
	Lendario = 15,
	Mitico = 40,
}

-- Taxa de fusão em Energia, por raridade do resultado
Config.FusionFee = {
	Comum = 25,
	Raro = 150,
	Epico = 1_000,
	Lendario = 8_000,
	Mitico = 50_000,
}

-- Combinação inválida devolve esta fração dos ingredientes
Config.FailedFusionRefund = 0.5

-- Heróis equipados
Config.StartingHeroSlots = 3
Config.MaxHeroSlots = 6

-- Rebirth
Config.RebirthMultiplier = 1.5 -- multiplicador permanente ganho a cada rebirth
Config.RebirthSlotBonus = 1 -- espaços de herói ganhos a cada rebirth

-- Invasão
Config.InvasionInterval = 15 * 60 -- segundos entre invasões
Config.InvasionWarning = 60 -- segundos de aviso antes do chefão aparecer

-- Mural dos Descobridores
Config.WallSize = 20 -- últimos descobridores mostrados no lobby

return Config
