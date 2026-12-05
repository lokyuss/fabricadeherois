--!strict
-- Receitas de fusão. SECRETO: fica no ServerStorage e nunca é enviado inteiro ao cliente.
-- A chave é feita com os ingredientes em ordem alfabética, então a ordem em que o
-- jogador coloca os poderes não importa. Use Fusions.KeyFor({ "Gelo", "Fogo" }).
--
-- Condições das fusões secretas:
--   Madrugada = entre 0h e 5h59 no horário de Brasília
--   Invasao   = durante uma invasão de vilão
--
-- Heróis com side = "Heroi" ou "Vilao" são exclusivos: a fusão só funciona para quem
-- escolheu esse lado (Caminho do Herói ou do Vilão, a partir do primeiro rebirth).

export type Rarity = "Comum" | "Raro" | "Epico" | "Lendario" | "Mitico"

export type Condition = "Madrugada" | "Invasao"

export type Side = "Heroi" | "Vilao"

export type Hero = {
	id: string,
	name: string,
	rarity: Rarity,
	condition: Condition?, -- se existir, a fusão só funciona nessa condição
	side: Side?, -- se existir, só quem escolheu esse lado consegue fundir
	batch: number?, -- lote de lançamento (nil = 1). Só vale com Config.ActiveHeroBatch >= batch
}

local Fusions = {}

function Fusions.KeyFor(ingredients: { string }): string
	local sorted = table.clone(ingredients)
	table.sort(sorted)
	return table.concat(sorted, "+")
end

local recipes: { [string]: Hero } = {}

local function add(ingredients: { string }, hero: Hero)
	recipes[Fusions.KeyFor(ingredients)] = hero
end

-- Versão 1: 30 heróis.
-- Dos 28 pares de poderes base, 22 viram herói e 6 são falsas pistas (não dão nada):
--   Fogo+Luz, Gelo+Metal, Vento+Metal, Terra+Luz, Terra+Sombra, Raio+Luz
-- Os outros 8 heróis vêm de nível 2 (herói + poder ou herói + herói) ou de 3 ingredientes.
-- Ids de heróis nunca podem ser iguais a ids de poderes (Powers.luau).

-- Comuns (4)
add({ "Fogo", "Gelo" }, { id = "Vapor", name = "Vapor", rarity = "Comum" })
add({ "Fogo", "Vento" }, { id = "Incendio", name = "Incêndio", rarity = "Comum" })
add({ "Gelo", "Vento" }, { id = "Nevasca", name = "Nevasca", rarity = "Comum" })
add({ "Gelo", "Terra" }, { id = "Geleira", name = "Geleira", rarity = "Comum" })

-- Raros (8)
add({ "Fogo", "Terra" }, { id = "Magma", name = "Magma", rarity = "Raro" })
add({ "Terra", "Vento" }, { id = "TempestadeDeAreia", name = "Tempestade de Areia", rarity = "Raro" })
add({ "Raio", "Vento" }, { id = "FuracaoEletrico", name = "Furacão Elétrico", rarity = "Raro" })
add({ "Fogo", "Raio" }, { id = "Plasma", name = "Plasma", rarity = "Raro" })
add({ "Gelo", "Raio" }, { id = "Granizo", name = "Granizo Elétrico", rarity = "Raro" })
add({ "Vento", "Sombra" }, { id = "NevoaSombria", name = "Névoa Sombria", rarity = "Raro" })
add({ "Terra", "Raio" }, { id = "Terremoto", name = "Terremoto", rarity = "Raro" })
add({ "Vapor", "Vento" }, { id = "Tormenta", name = "Tormenta", rarity = "Raro" }) -- nível 2

-- Épicos (8)
add({ "Fogo", "Metal" }, { id = "Forja", name = "Forja", rarity = "Epico" })
add({ "Raio", "Metal" }, { id = "TitaMagnetico", name = "Titã Magnético", rarity = "Epico" })
add({ "Luz", "Gelo" }, { id = "Cristal", name = "Cristal", rarity = "Epico" })
add({ "Luz", "Vento" }, { id = "Aurora", name = "Aurora", rarity = "Epico" })
add({ "Metal", "Terra" }, { id = "ColossoDeFerro", name = "Colosso de Ferro", rarity = "Epico" })
add({ "Luz", "Metal" }, { id = "PaladinoCromado", name = "Paladino Cromado", rarity = "Epico" })
add({ "Gelo", "Magma" }, { id = "Obsidiana", name = "Obsidiana", rarity = "Epico" }) -- nível 2
add({ "ColossoDeFerro", "Fogo" }, { id = "GiganteFundido", name = "Gigante Fundido", rarity = "Epico" }) -- nível 2

-- Lendários (7)
add({ "Raio", "Sombra" }, { id = "TempestadeNegra", name = "Tempestade Negra", rarity = "Lendario" })
add({ "Luz", "Sombra" }, { id = "Eclipse", name = "Eclipse", rarity = "Lendario" })
add({ "Metal", "Sombra" }, { id = "LaminaFantasma", name = "Lâmina Fantasma", rarity = "Lendario" })
add({ "Fogo", "Sombra" }, { id = "BrasaSombria", name = "Brasa Sombria", rarity = "Lendario" })
add({ "Forja", "Raio" }, { id = "ArmaduraViva", name = "Armadura Viva", rarity = "Lendario" }) -- nível 2
add({ "Metal", "Plasma" }, { id = "CiborgueDePlasma", name = "Ciborgue de Plasma", rarity = "Lendario" }) -- nível 2
add({ "Aurora", "Sombra" }, { id = "Crepusculo", name = "Crepúsculo", rarity = "Lendario" }) -- nível 2

-- Míticos, secretos (3)
add({ "Sombra", "Gelo" }, { id = "CeifadorDoInverno", name = "Ceifador do Inverno", rarity = "Mitico", condition = "Madrugada" })
add({ "Fogo", "Raio", "Luz" }, { id = "Supernova", name = "Supernova", rarity = "Mitico", condition = "Invasao" })
add({ "Eclipse", "Raio" }, { id = "ArautoDoVazio", name = "Arauto do Vazio", rarity = "Mitico", condition = "Madrugada" }) -- nível 2

-- Exclusivos do Caminho do Herói (3)
add({ "Aurora", "Luz" }, { id = "GuardiaoSolar", name = "Guardião Solar", rarity = "Lendario", side = "Heroi" })
add({ "Luz", "Metal", "Vento" }, { id = "SentinelaAlada", name = "Sentinela Alada", rarity = "Epico", side = "Heroi" })
add({ "Cristal", "GuardiaoSolar" }, { id = "CoracaoEstelar", name = "Coração Estelar", rarity = "Mitico", side = "Heroi" }) -- nível 3

-- Exclusivos do Caminho do Vilão (3)
add({ "BrasaSombria", "Vento" }, { id = "SenhorDasCinzas", name = "Senhor das Cinzas", rarity = "Lendario", side = "Vilao" })
add({ "Geleira", "Sombra" }, { id = "CarcereiroGlacial", name = "Carcereiro Glacial", rarity = "Epico", side = "Vilao" })
add({ "LaminaFantasma", "SenhorDasCinzas" }, { id = "AbismoVivo", name = "Abismo Vivo", rarity = "Mitico", side = "Vilao" }) -- nível 3

-- Lote 2 (8): pronto, mas só entra no jogo com Config.ActiveHeroBatch = 2.
-- Enquanto o lote não está ativo, essas combinações se comportam como inválidas.
add({ "Fogo", "Gelo", "Vento" }, { id = "CicloneTermico", name = "Ciclone Térmico", rarity = "Raro", batch = 2 })
add({ "Nevasca", "Raio" }, { id = "TempestadePolar", name = "Tempestade Polar", rarity = "Raro", batch = 2 }) -- nível 2
add({ "Incendio", "Terra" }, { id = "VulcaoErrante", name = "Vulcão Errante", rarity = "Raro", batch = 2 }) -- nível 2
add({ "Granizo", "Metal" }, { id = "CouracaDeGranizo", name = "Couraça de Granizo", rarity = "Epico", batch = 2 }) -- nível 2
add({ "Metal", "Terremoto" }, { id = "PunhoSismico", name = "Punho Sísmico", rarity = "Epico", batch = 2 }) -- nível 2
add({ "Luz", "Tormenta" }, { id = "PrismaDaTormenta", name = "Prisma da Tormenta", rarity = "Epico", batch = 2 }) -- nível 3
add({ "Obsidiana", "Raio" }, { id = "LancaDeObsidiana", name = "Lança de Obsidiana", rarity = "Lendario", batch = 2 }) -- nível 3
add({ "Sombra", "TitaMagnetico" }, { id = "TitaSombrio", name = "Titã Sombrio", rarity = "Mitico", condition = "Invasao", batch = 2 }) -- nível 2

Fusions.Recipes = recipes

-- Heróis por id, para consultar raridade e nome sem saber a receita.
local heroesById: { [string]: Hero } = {}
for _, hero in recipes do
	heroesById[hero.id] = hero
end
Fusions.HeroesById = heroesById

-- Ingredientes de cada herói (usado só pela Dica de fusão, que revela a receita).
local ingredientsById: { [string]: { string } } = {}
for key, hero in recipes do
	ingredientsById[hero.id] = string.split(key, "+")
end

function Fusions.IngredientsFor(heroId: string): { string }?
	local list = ingredientsById[heroId]
	return if list then table.clone(list) else nil
end

return Fusions
