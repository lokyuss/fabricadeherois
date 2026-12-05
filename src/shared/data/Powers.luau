--!strict
-- Poderes base da versão 1. Preço em Energia; zone = zona do mapa onde a loja vende.
-- Sombra também cai como recompensa de invasão.

export type Power = {
	id: string,
	name: string,
	price: number,
	zone: number,
}

local Powers: { [string]: Power } = {
	Fogo = { id = "Fogo", name = "Fogo", price = 50, zone = 1 },
	Gelo = { id = "Gelo", name = "Gelo", price = 50, zone = 1 },
	Vento = { id = "Vento", name = "Vento", price = 120, zone = 1 },
	Terra = { id = "Terra", name = "Terra", price = 400, zone = 2 },
	Raio = { id = "Raio", name = "Raio", price = 900, zone = 2 },
	Metal = { id = "Metal", name = "Metal", price = 3_000, zone = 3 },
	Luz = { id = "Luz", name = "Luz", price = 8_000, zone = 3 },
	Sombra = { id = "Sombra", name = "Sombra", price = 20_000, zone = 4 },
}

return Powers
