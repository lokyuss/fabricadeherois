--!strict
-- Registro global de descobertas e anúncios. O coração do jogo.
--
-- Quando uma fusão dá certo (FusionService.HeroCreated):
-- 1. Tenta gravar o jogador como descobridor do herói no DataStore "Descobertas_v1",
--    chave "heroi_<id>". O UpdateAsync só grava se a chave estiver vazia, então mesmo
--    que duas pessoas fundam ao mesmo tempo em servidores diferentes, só uma ganha.
-- 2. Ganhou: título "Descobridor: <herói>", Config.FirstDiscoveryGems (+ bônus VIP) e anúncio dourado
--    em TODOS os servidores (MessagingService), Remote Discovery com kind = "global".
-- 3. Não ganhou, mas ninguém neste servidor tinha feito esse herói ainda:
--    anúncio menor só neste servidor (kind = "server").
--
-- Para os outros serviços: DiscoveryService.GetDiscoverer(heroId) -> { userId, name, time }?
--
-- No Studio sem acesso às APIs, o registro fica só na memória (some ao fechar o teste).

local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local FusionService = require(script.Parent.FusionService)
local LeaderboardService = require(script.Parent.LeaderboardService)

export type Discoverer = { userId: number, name: string, time: number }

local STORE_NAME = "Descobertas_v1"
local TOPIC = "Descoberta"
local MAX_TRIES = 3

local DiscoveryService = {}

local store: DataStore? = nil
local useMemory = false
local memoryRegistry: { [string]: Discoverer } = {} -- usado só no Studio sem API
local cache: { [string]: Discoverer } = {} -- descobridores já conhecidos por este servidor
local madeInThisServer: { [string]: boolean } = {}
local discoveryRemote: RemoteEvent

local function keyFor(heroId: string): string
	return `heroi_{heroId}`
end

-- Tenta gravar o jogador como descobridor. Retorna (ganhou, descobridor atual).
local function claim(heroId: string, player: Player): (boolean, Discoverer?)
	local mine: Discoverer = { userId = player.UserId, name = player.Name, time = os.time() }

	if useMemory then
		local existing = memoryRegistry[heroId]
		if existing then
			return false, existing
		end
		memoryRegistry[heroId] = mine
		return true, mine
	end

	for attempt = 1, MAX_TRIES do
		local won = false
		local current: Discoverer? = nil
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(keyFor(heroId), function(old: any)
				if old ~= nil then
					current = old
					won = false
					return nil -- já tem dono: não grava nada
				end
				current = mine
				won = true
				return mine
			end)
		end)
		if ok then
			return won, current
		end
		warn(`[DiscoveryService] Falha ao gravar {heroId} (tentativa {attempt}): {err}`)
		task.wait(attempt)
	end
	return false, nil
end

function DiscoveryService.GetDiscoverer(heroId: string): Discoverer?
	if cache[heroId] then
		return cache[heroId]
	end
	if useMemory then
		return memoryRegistry[heroId]
	end
	local ok, result = pcall(function()
		return (store :: DataStore):GetAsync(keyFor(heroId))
	end)
	if ok and result ~= nil then
		cache[heroId] = result
		return result
	end
	return nil
end

local function announceToServer(payload: any)
	discoveryRemote:FireAllClients(payload)
end

local function announceGlobal(payload: any)
	if useMemory then
		announceToServer(payload)
		return
	end
	local ok, err = pcall(function()
		MessagingService:PublishAsync(TOPIC, payload)
	end)
	if not ok then
		-- Sem MessagingService, pelo menos este servidor vê o anúncio.
		warn(`[DiscoveryService] Anúncio global falhou: {err}`)
		announceToServer(payload)
	end
end

local function onHeroCreated(player: Player, hero: any, _isNewForPlayer: boolean)
	local heroId: string = hero.id
	local firstInServer = not madeInThisServer[heroId]
	madeInThisServer[heroId] = true

	-- Já sabemos quem descobriu: não precisa ir ao DataStore.
	if cache[heroId] == nil then
		local won, discoverer = claim(heroId, player)
		if discoverer then
			cache[heroId] = discoverer
		end
		if won then
			DataService.Update(player, function(data)
				table.insert(data.titles, `Descobridor: {hero.name}`)
				data.gems += Config.GemsWithVip(Config.FirstDiscoveryGems, table.find(data.passes, "VIP") ~= nil)
			end)
			print(`[DiscoveryService] {player.Name} é o PRIMEIRO do mundo a criar {hero.name}!`)
			LeaderboardService.RecordFirstDiscovery(player, hero.name, hero.rarity)
			announceGlobal({
				kind = "global",
				heroId = heroId,
				heroName = hero.name,
				rarity = hero.rarity,
				playerName = player.Name,
			})
			return
		end
	end

	if firstInServer then
		announceToServer({
			kind = "server",
			heroId = heroId,
			heroName = hero.name,
			rarity = hero.rarity,
			playerName = player.Name,
		})
	end
end

function DiscoveryService.Init()
	discoveryRemote = Remotes.Get(Remotes.Names.Discovery)

	local ok = pcall(function()
		store = DataStoreService:GetDataStore(STORE_NAME)
		-- No Studio, confere se há acesso às APIs (sem acesso, GetAsync dá erro).
		if RunService:IsStudio() then
			(store :: DataStore):GetAsync("teste_de_acesso")
		end
	end)
	if not ok then
		useMemory = true
		warn("[DiscoveryService] Sem acesso ao DataStore: registro de descobertas só na memória (teste)")
	end
end

function DiscoveryService.Start()
	FusionService.HeroCreated:Connect(onHeroCreated)

	if not useMemory then
		task.spawn(function()
			local ok, err = pcall(function()
				MessagingService:SubscribeAsync(TOPIC, function(message)
					local payload = message.Data
					if type(payload) == "table" and type(payload.heroId) == "string" then
						cache[payload.heroId] = cache[payload.heroId]
							or { userId = 0, name = payload.playerName, time = os.time() }
						madeInThisServer[payload.heroId] = true
						announceToServer(payload)
						LeaderboardService.RefreshSoon()
					end
				end)
			end)
			if not ok then
				warn(`[DiscoveryService] Não foi possível ouvir anúncios de outros servidores: {err}`)
			end
		end)
	end
end

return DiscoveryService
