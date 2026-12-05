--!strict
-- Receitas de fusão. SECRETO: fica no ServerStorage e nunca é enviado inteiro ao cliente.
-- A chave é feita com os ingredientes em ordem alfabética, então a ordem em que o
-- jogador coloca os poderes não importa. Use Fusions.KeyFor({ "Gelo", "Fogo" }).
--
-- Lista parcial (os exemplos do plano). Completar até os 30 heróis da versão 1.

export type Rarity = "Comum" | "Raro" | "Epico" | "Lendario" | "Mitico"

export type Condition = "Madrugada" | "Invasao"

export type Hero = {
	id: string,
	name: string,
	rarity: Rarity,
	condition: Condition?, -- se existir, a fusão só funciona nessa condição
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

-- Comuns
add({ "Fogo", "Gelo" }, { id = "Vapor", name = "Vapor", rarity = "Comum" })
add({ "Fogo", "Vento" }, { id = "Incendio", name = "Incêndio", rarity = "Comum" })
add({ "Gelo", "Vento" }, { id = "Nevasca", name = "Nevasca", rarity = "Comum" })

-- Raros
add({ "Fogo", "Terra" }, { id = "Magma", name = "Magma", rarity = "Raro" })
add({ "Terra", "Vento" }, { id = "TempestadeDeAreia", name = "Tempestade de Areia", rarity = "Raro" })
add({ "Raio", "Vento" }, { id = "FuracaoEletrico", name = "Furacão Elétrico", rarity = "Raro" })

-- Épicos
add({ "Fogo", "Metal" }, { id = "Forja", name = "Forja", rarity = "Epico" })
add({ "Raio", "Metal" }, { id = "TitaMagnetico", name = "Titã Magnético", rarity = "Epico" })
add({ "Luz", "Gelo" }, { id = "Cristal", name = "Cristal", rarity = "Epico" })

-- Lendários
add({ "Raio", "Sombra" }, { id = "TempestadeNegra", name = "Tempestade Negra", rarity = "Lendario" })
add({ "Luz", "Sombra" }, { id = "Eclipse", name = "Eclipse", rarity = "Lendario" })
add({ "Forja", "Raio" }, { id = "ArmaduraViva", name = "Armadura Viva", rarity = "Lendario" }) -- nível 2: herói + poder

-- Míticos (secretos)
add({ "Sombra", "Gelo" }, { id = "CeifadorDoInverno", name = "Ceifador do Inverno", rarity = "Mitico", condition = "Madrugada" })
add({ "Fogo", "Raio", "Luz" }, { id = "Supernova", name = "Supernova", rarity = "Mitico", condition = "Invasao" })

Fusions.Recipes = recipes

-- Heróis por id, para consultar raridade e nome sem saber a receita.
local heroesById: { [string]: Hero } = {}
for _, hero in recipes do
	heroesById[hero.id] = hero
end
Fusions.HeroesById = heroesById

return Fusions
