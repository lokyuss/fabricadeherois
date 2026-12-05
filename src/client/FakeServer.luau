--!strict
-- Servidor de mentira, usado só quando DevFlags.UseFakeServer = true (e só no Studio).
-- Imita o EconomyService, o FusionService e os Remotes DataChanged, FuseResult e Discovery
-- no formato exato do contrato (docs/PLANO-DA-DUPLA.md), para testar as telas antes do
-- servidor de verdade ficar pronto.
--
-- Este arquivo NÃO usa nenhum Remote: o cliente travaria esperando os que o servidor ainda não cria.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Powers = require(ReplicatedStorage.Shared.data.Powers)
local FusionFee = require(script.Parent.FusionFee)

type Listener = (payload: any) -> ()
type FakeHero = { id: string, name: string, rarity: string }

-- Perfil novo só tem a zona 1 liberada (maxZone do ProfileTemplate). O servidor vende até ela.
local FAKE_MAX_ZONE = 1
-- Fusões por segundo, igual ao RateLimiter do FusionService.
local FUSES_PER_SECOND = 3
-- Atraso de mentira, para as telas não contarem com resposta instantânea.
local FAKE_LATENCY = 0.1

-- Fusões SÓ DE TESTE. O código do cliente pode ser lido por qualquer jogador, então
-- estas combinações NÃO podem ser receitas de verdade (as reais ficam em src/serverdata,
-- que o cliente nunca lê). Os heróis daqui não existem no jogo.
local FAKE_HEROES: { [string]: FakeHero } = {
	TesteChamaDupla = { id = "TesteChamaDupla", name = "Chama Dupla (teste)", rarity = "Comum" },
	TesteGeloDuplo = { id = "TesteGeloDuplo", name = "Gelo Duplo (teste)", rarity = "Comum" },
	TesteTrio = { id = "TesteTrio", name = "Trio Elemental (teste)", rarity = "Raro" },
	TesteFenix = { id = "TesteFenix", name = "Fênix de Teste", rarity = "Epico" },
}

local function keyFor(ingredients: { string }): string
	local sorted = table.clone(ingredients)
	table.sort(sorted)
	return table.concat(sorted, "+")
end

local FAKE_RECIPES: { [string]: FakeHero } = {
	[keyFor({ "Fogo", "Fogo" })] = FAKE_HEROES.TesteChamaDupla,
	[keyFor({ "Gelo", "Gelo" })] = FAKE_HEROES.TesteGeloDuplo,
	[keyFor({ "Fogo", "Gelo", "Vento" })] = FAKE_HEROES.TesteTrio,
	[keyFor({ "TesteChamaDupla", "Vento" })] = FAKE_HEROES.TesteFenix, -- herói + poder
}

local FakeServer = {}

-- Perfil visível do jogador, igual ao que o DataChanged manda.
local data = {
	energy = 0,
	gems = 0,
	fragments = 0,
	powers = {} :: { [string]: number },
	heroes = {} :: { [string]: number },
	equipped = {} :: { string },
	rebirths = 0,
	discoveries = {} :: { string },
}

local dataListeners: { Listener } = {}
local fuseResultListeners: { Listener } = {}
local discoveryListeners: { Listener } = {}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- Equivale a um Remote:FireClient: manda uma cópia, como se tivesse passado pela rede.
local function fire(listeners: { Listener }, payload: any)
	for _, listener in listeners do
		task.spawn(listener, deepCopy(payload))
	end
end

local function push()
	fire(dataListeners, data)
end

-- Limite de pedidos por segundo, como o RateLimiter do servidor.
local function newLimiter(perSecond: number): () -> boolean
	local windowStart = 0
	local count = 0
	return function()
		local now = os.clock()
		if now - windowStart >= 1 then
			windowStart = now
			count = 0
		end
		count += 1
		return count <= perSecond
	end
end

local allowRequest = newLimiter(Config.MaxRequestsPerSecond)
local allowFuse = newLimiter(FUSES_PER_SECOND)

-- Usado pelo PlayerState no lugar do Remote DataChanged. Recebe os dados atuais logo em seguida.
function FakeServer.Subscribe(listener: Listener)
	table.insert(dataListeners, listener)
	task.defer(listener, deepCopy(data))
end

-- No lugar do Remote FuseResult.
function FakeServer.SubscribeFuseResult(listener: Listener)
	table.insert(fuseResultListeners, listener)
end

-- No lugar do Remote Discovery.
function FakeServer.SubscribeDiscovery(listener: Listener)
	table.insert(discoveryListeners, listener)
end

function FakeServer.Train()
	if not allowRequest() then
		return
	end
	task.delay(FAKE_LATENCY, function()
		data.energy += Config.BaseEnergyPerTrain
		push()
	end)
end

function FakeServer.BuyPower(powerId: any)
	if not allowRequest() then
		return
	end
	if type(powerId) ~= "string" then
		return
	end
	local power = Powers[powerId]
	if power == nil or power.zone > FAKE_MAX_ZONE then
		return
	end
	task.delay(FAKE_LATENCY, function()
		if data.energy < power.price then
			return
		end
		data.energy -= power.price
		data.powers[power.id] = (data.powers[power.id] or 0) + 1
		push()
	end)
end

local function ownedCount(id: string): number
	return data.powers[id] or data.heroes[id] or 0
end

local function removeOne(id: string)
	if data.powers[id] then
		data.powers[id] -= 1
		if data.powers[id] <= 0 then
			data.powers[id] = nil
		end
	elseif data.heroes[id] then
		data.heroes[id] -= 1
		if data.heroes[id] <= 0 then
			data.heroes[id] = nil
			-- Herói que acabou sai dos equipados, como no FusionService.
			local index = table.find(data.equipped, id)
			if index then
				table.remove(data.equipped, index)
			end
		end
	end
end

local function addOne(id: string)
	if Powers[id] then
		data.powers[id] = (data.powers[id] or 0) + 1
	else
		data.heroes[id] = (data.heroes[id] or 0) + 1
	end
end

local function fakeRarityOf(heroId: string): string?
	local hero = FAKE_HEROES[heroId]
	return if hero then hero.rarity else nil
end

-- Mesmas regras do FusionService: confere os itens, cobra a taxa pelos ingredientes,
-- combinação inválida gasta tudo e devolve uma parte sorteada.
local function fuse(ingredients: { string })
	local needed: { [string]: number } = {}
	for _, id in ingredients do
		needed[id] = (needed[id] or 0) + 1
	end
	for id, amount in needed do
		if ownedCount(id) < amount then
			fire(fuseResultListeners, { success = false, reason = "missing" })
			return
		end
	end

	local fee = FusionFee.For(ingredients, fakeRarityOf)
	if fee == nil then
		fire(fuseResultListeners, { success = false, reason = "missing" })
		return
	end
	if data.energy < fee then
		fire(fuseResultListeners, { success = false, reason = "noEnergy", fee = fee })
		return
	end
	data.energy -= fee

	for _, id in ingredients do
		removeOne(id)
	end

	local hero = FAKE_RECIPES[keyFor(ingredients)]
	if hero == nil then
		local shuffled = table.clone(ingredients)
		for i = #shuffled, 2, -1 do
			local j = math.random(i)
			shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
		end
		local refunded = {}
		for i = 1, math.floor(#ingredients * Config.FailedFusionRefund) do
			table.insert(refunded, shuffled[i])
			addOne(shuffled[i])
		end
		push()
		fire(fuseResultListeners, { success = false, reason = "invalid", fee = fee, refunded = refunded })
		return
	end

	local isNew = table.find(data.discoveries, hero.id) == nil
	data.heroes[hero.id] = (data.heroes[hero.id] or 0) + 1
	if isNew then
		table.insert(data.discoveries, hero.id)
	end
	push()
	fire(fuseResultListeners, {
		success = true,
		heroId = hero.id,
		heroName = hero.name,
		rarity = hero.rarity,
		isNew = isNew,
		fee = fee,
	})

	-- Primeira vez: finge que ninguém no mundo tinha criado esse herói ainda.
	if isNew then
		fire(discoveryListeners, {
			kind = "global",
			heroId = hero.id,
			heroName = hero.name,
			rarity = hero.rarity,
			playerName = Players.LocalPlayer.Name,
		})
		-- E logo depois um "outro jogador" do servidor, só para testar a faixa menor e a fila.
		fire(discoveryListeners, {
			kind = "server",
			heroId = hero.id,
			heroName = hero.name,
			rarity = hero.rarity,
			playerName = "JogadorDeTeste",
		})
	end
end

function FakeServer.Fuse(value: any)
	if not allowFuse() then
		return
	end
	-- Mesmo formato que o servidor aceita: lista com 2 ou 3 textos.
	if type(value) ~= "table" or #value < 2 or #value > 3 then
		return
	end
	local ingredients: { string } = {}
	for i = 1, #value do
		if type(value[i]) ~= "string" then
			return
		end
		table.insert(ingredients, value[i])
	end
	task.delay(FAKE_LATENCY, fuse, ingredients)
end

return FakeServer
