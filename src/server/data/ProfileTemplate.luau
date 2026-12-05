--!strict
-- Perfil inicial de um jogador novo. O ProfileStore completa perfis antigos com
-- os campos que faltarem (Reconcile), então dá para adicionar campos novos aqui.
--
-- Regras do ProfileStore: nada de Instances, Vector3/Color3, funções, tabelas
-- misturadas (números e textos como chave) ou listas com buracos.

export type ProfileData = {
	energy: number,
	gems: number,
	fragments: number,
	powers: { [string]: number }, -- id do poder -> quantidade
	heroes: { [string]: number }, -- id do herói -> quantidade
	equipped: { string }, -- ids dos heróis equipados
	rebirths: number,
	maxZone: number, -- maior zona liberada (as lojas só vendem poderes até essa zona)
	discoveries: { string }, -- heróis que o jogador descobriu (no servidor ou no mundo)
	titles: { string }, -- títulos ganhos (ex.: primeiro descobridor de um herói)
	side: string?, -- "Heroi" ou "Vilao", escolhido no primeiro rebirth
	passes: { string }, -- game passes que o jogador tem (cópia: quem manda é o Roblox, conferido ao entrar)
	boostEndsAt: number, -- os.time() em que acaba o Boost 2x (0 = sem boost)
	hints: { string }, -- heróis revelados por Dica de fusão
	purchaseIds: { string }, -- últimas compras de Robux já entregues (evita entregar duas vezes)
	lastSeen: number, -- os.time() da última vez online (ganho offline); 0 = nunca
	daily: { lastDay: number, streak: number }, -- recompensa diária: dia do último resgate e sequência
	quests: { day: number, list: { { id: string, progress: number, claimed: boolean } } }, -- missões do dia
	stats: {
		totalEnergy: number, -- Energia ganha desde o começo (para rankings)
		fusions: number,
	},
}

local ProfileTemplate: ProfileData = {
	energy = 0,
	gems = 0,
	fragments = 0,
	powers = {},
	heroes = {},
	equipped = {},
	rebirths = 0,
	maxZone = 1,
	discoveries = {},
	titles = {},
	side = nil,
	passes = {},
	boostEndsAt = 0,
	hints = {},
	purchaseIds = {},
	lastSeen = 0,
	daily = { lastDay = 0, streak = 0 },
	quests = { day = 0, list = {} },
	stats = {
		totalEnergy = 0,
		fusions = 0,
	},
}

return ProfileTemplate
