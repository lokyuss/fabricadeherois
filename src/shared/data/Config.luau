--!strict
-- Números de balanceamento do jogo. Valores iniciais do plano: ajuste depois dos testes.

local Config = {}

-- Farm
Config.BaseEnergyPerTrain = 1 -- Energia por clique, antes dos multiplicadores
Config.MaxRequestsPerSecond = 10 -- limite de pedidos por jogador (anti-trapaça)
-- Distância máxima (studs) da superfície do TrainPoint para o treino valer.
-- O ClickDetector do TrainPoint deve usar MaxActivationDistance = Config.TrainRange,
-- senão o jogador clica de longe, vê o efeito e não ganha nada.
Config.TrainRange = 32

-- Heróis equipados somam bônus: ganho = 1 + soma de (multiplicador da raridade - 1).
-- Ex.: um Comum (1,5) e um Raro (3) equipados -> 1 + 0,5 + 2 = 3,5x.

-- Multiplicador de cada raridade enquanto o herói está equipado
Config.RarityMultiplier = {
	Comum = 1.5,
	Raro = 3,
	Epico = 6,
	Lendario = 15,
	Mitico = 40,
}

-- Taxa de fusão em Energia. Depende só dos ingredientes (não do resultado), para a
-- taxa não denunciar se a combinação existe:
--   poder base usado  -> metade do preço dele na loja (Config.PowerFeeFraction)
--   herói usado       -> valor abaixo, pela raridade do herói
-- A taxa é cobrada mesmo se a combinação não der em nada.
Config.PowerFeeFraction = 0.5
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
Config.RebirthBaseCost = 10_000 -- Energia para o primeiro rebirth
Config.RebirthCostGrowth = 2 -- cada rebirth seguinte custa o dobro

-- Zonas: Energia para abrir o portão de cada zona (zona 1 já começa aberta).
-- Tem que abrir em ordem: só dá para abrir a zona N com a zona N-1 aberta.
Config.ZoneUnlockCost = {
	[2] = 1_500,
	[3] = 12_000,
	[4] = 60_000,
}

-- Funções de cálculo (servidor e cliente usam as mesmas, para a tela mostrar o valor certo).
function Config.RebirthCost(rebirths: number): number
	return Config.RebirthBaseCost * Config.RebirthCostGrowth ^ rebirths
end

function Config.HeroSlots(rebirths: number): number
	return math.min(Config.StartingHeroSlots + rebirths * Config.RebirthSlotBonus, Config.MaxHeroSlots)
end

-- Invasão
Config.InvasionInterval = 15 * 60 -- segundos entre invasões
Config.InvasionWarning = 60 -- segundos de aviso antes do chefão aparecer
Config.InvasionDuration = 120 -- segundos para derrotar o chefão antes de ele fugir
-- No Studio, tempos curtos para testar (o jogo publicado usa os de cima).
Config.InvasionIntervalStudio = 45
Config.InvasionWarningStudio = 5

Config.BossBaseHealth = 2_000 -- vida do chefão com 1 jogador
Config.BossHealthPerPlayer = 1_500 -- vida a mais por jogador extra no servidor
Config.BossDamagePerHit = 10 -- dano por ataque, vezes o multiplicador do jogador
Config.BossAttackRange = 60 -- distância máxima (studs) da borda do chefão para o ataque valer

-- Recompensa de quem participou (causou dano):
Config.InvasionEnergyPerDamage = 2 -- Energia por ponto de dano causado
Config.InvasionMinEnergy = 100 -- mínimo garantido para quem participou
Config.InvasionFragments = 3 -- Fragmentos de Vilão por participante (+2 para o maior dano)
Config.InvasionSombraChance = 0.15 -- chance de ganhar um poder Sombra (o maior dano sempre ganha)
Config.InvasionEscapePenalty = 0.5 -- se o chefão fugir, a recompensa é multiplicada por isto

-- Mural dos Descobridores
Config.WallSize = 20 -- últimos descobridores mostrados no lobby
Config.LeaderboardSize = 10 -- quantos aparecem em cada ranking
Config.LeaderboardRefresh = 60 -- segundos entre atualizações dos rankings

-- Descobertas
Config.FirstDiscoveryGems = 50 -- Gemas para quem descobre um herói antes de todo mundo

return Config
