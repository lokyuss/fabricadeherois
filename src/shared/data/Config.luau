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

-- Lotes de heróis: o lote 2 já está no Fusions.luau. Para lançar, mude para 2 e publique.
Config.ActiveHeroBatch = 1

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

-- Caminho do Herói ou do Vilão (escolhido a partir do primeiro rebirth)
Config.SideUnlockRebirths = 1 -- rebirths necessários para escolher um lado
Config.SideSwitchGems = 300 -- Gemas para trocar de lado depois da primeira escolha (a primeira é grátis)
Config.HeroSideMultiplier = 1.25 -- Herói: +25% no multiplicador (treino, auto-treino e dano no chefão)
Config.VillainFeeDiscount = 0.3 -- Vilão: taxa de fusão 30% mais barata
Config.VillainFragmentMultiplier = 2 -- Vilão: Fragmentos da invasão em dobro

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

-- extraSlotPass: o jogador tem o game pass "Espaço extra" (soma por cima do limite).
function Config.HeroSlots(rebirths: number, extraSlotPass: boolean?): number
	local slots = math.min(Config.StartingHeroSlots + rebirths * Config.RebirthSlotBonus, Config.MaxHeroSlots)
	return slots + (if extraSlotPass then Config.ExtraSlotPassBonus else 0)
end

-- Taxa de fusão depois do desconto do lado (o cliente usa para mostrar o valor certo).
function Config.FeeForSide(fee: number, side: string?): number
	return if side == "Vilao" then math.ceil(fee * (1 - Config.VillainFeeDiscount)) else fee
end

-- Gemas ganhas com o bônus do VIP (arredonda para baixo).
function Config.GemsWithVip(amount: number, isVip: boolean): number
	return if isVip then math.floor(amount * (1 + Config.VipGemBonus)) else amount
end

-- Energia do Pacote de Energia: uma fração do próximo rebirth, para valer em qualquer fase.
function Config.EnergyPackAmount(rebirths: number): number
	return math.floor(Config.RebirthCost(rebirths) * Config.EnergyPackFraction)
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

-- Robux (MonetizationService)
-- Regra: nada que se compra com Robux dá a primeira descoberta de um herói.
-- Os ids vêm do Creator Dashboard (experiência Fábrica de Heróis). Id 0 = não criado (o servidor ignora).
-- No Studio dá para testar com os atalhos do DevTools, sem comprar.
-- Preço em Robux fica no Dashboard: os produtos já estão com os preços abaixo;
-- os passes foram criados sem estar à venda (os preços nos comentários são sugestões).
Config.GamePasses = {
	EnergiaX2 = 2108840368, -- Energia 2x para sempre (sugestão: 199 Robux)
	AutoTreino = 2108929667, -- treina sozinho perto do ponto de treino (sugestão: 249 Robux)
	EspacoExtra = 2107694511, -- +1 espaço de herói, acima do limite (sugestão: 149 Robux)
	VIP = 2111350344, -- tag VIP e +20% de Gemas (sugestão: 299 Robux)
	FusaoSegura = 2109745460, -- fusão inválida devolve todos os ingredientes (sugestão: 99 Robux)
	CacadorDeViloes = 2107484576, -- recompensa da invasão em dobro (sugestão: 149 Robux)
}

Config.Products = {
	GemasP = 3740271902, -- pacote pequeno de Gemas (sugestão: 49 Robux)
	GemasM = 3740272141, -- pacote médio de Gemas (sugestão: 199 Robux)
	GemasG = 3740272334, -- pacote grande de Gemas (sugestão: 399 Robux)
	Energia = 3740272512, -- Pacote de Energia (sugestão: 99 Robux)
	Dica = 3740272739, -- Dica de fusão (sugestão: 75 Robux)
	Boost = 3740272921, -- Boost 2x por 15 min (sugestão: 49 Robux)
}

Config.GemPacks = {
	GemasP = 100,
	GemasM = 550,
	GemasG = 1_200,
}

Config.EnergyPassMultiplier = 2 -- game pass Energia 2x
Config.AutoTrainPerSecond = 3 -- treinos por segundo do Auto-treino (o clique manual vai até 10)
Config.ExtraSlotPassBonus = 1 -- espaços de herói do game pass Espaço extra
Config.VipGemBonus = 0.2 -- VIP: +20% em todas as Gemas ganhas
Config.SafeFusionRefund = 1 -- Fusão Segura: fração devolvida quando a fusão não dá nada
Config.VillainHunterMultiplier = 2 -- Caçador de Vilões: Energia e Fragmentos da invasão

Config.EnergyPackFraction = 0.25 -- Pacote de Energia = 25% do custo do próximo rebirth
Config.BoostMultiplier = 2 -- Boost temporário
Config.BoostDuration = 15 * 60 -- segundos; comprar de novo soma tempo

-- Loja de Gemas (Remote UseGems)
Config.HintGemCost = 100 -- Dica de fusão
Config.BoostGemCost = 60 -- Boost 2x por 15 min
-- Dica comprada com Robux quando não há nenhum herói para revelar: entrega estas Gemas no lugar.
Config.HintFallbackGems = 150

Config.PurchaseIdCacheSize = 50 -- quantas compras de Robux o perfil guarda para não entregar duas vezes

-- Retenção (RetentionService)
-- Dia do jogo = dia no horário de Brasília (vira à meia-noite).
function Config.GameDay(now: number): number
	return math.floor((now - 3 * 3600) / 86400)
end

-- Ganho offline: Energia por segundo fora do jogo (x multiplicador do jogador), até um limite.
Config.OfflineEnergyPerSecond = 0.25
Config.OfflineMaxHours = 8
Config.OfflineMinMinutes = 5 -- menos que isso fora do jogo não conta

-- Recompensa diária: 7 dias em sequência, depois recomeça. Perder um dia volta para o dia 1.
-- gems = Gemas; energyFraction = fração do custo do próximo rebirth; boostMinutes = Boost 2x.
Config.DailyRewards = {
	{ gems = 10 },
	{ energyFraction = 0.1 },
	{ gems = 20 },
	{ energyFraction = 0.2 },
	{ gems = 30 },
	{ boostMinutes = 15 },
	{ gems = 75 },
}

-- Missões do dia: Config.QuestsPerDay sorteadas desta lista (iguais o dia todo para o jogador).
-- kind: train (cliques de treino), buy (poderes comprados), fuse (fusões que deram certo),
-- newHero (heróis novos para o jogador), boss (ataques que acertaram o chefão).
Config.QuestsPerDay = 3
Config.QuestPool = {
	{ id = "Treinar200", kind = "train", goal = 200, gems = 10, text = "Treine 200 vezes" },
	{ id = "Treinar500", kind = "train", goal = 500, gems = 20, text = "Treine 500 vezes" },
	{ id = "Comprar5", kind = "buy", goal = 5, gems = 10, text = "Compre 5 poderes" },
	{ id = "Fundir3", kind = "fuse", goal = 3, gems = 15, text = "Faça 3 fusões" },
	{ id = "HeroiNovo", kind = "newHero", goal = 1, gems = 25, text = "Crie um herói que você ainda não tinha" },
	{ id = "Chefao20", kind = "boss", goal = 20, gems = 20, text = "Acerte o chefão 20 vezes" },
}

return Config
