--!strict
-- Rankings e Mural dos Descobridores.
--
-- - Mural: os últimos Config.WallSize descobridores globais (DataStore "Mural_v1", chave "mural").
-- - Ranking de descobertas: quantos heróis cada jogador descobriu primeiro no mundo
--   (OrderedDataStore "RankingDescobertas_v1").
-- - Ranking de Energia: Energia total ganha desde o começo (OrderedDataStore "RankingEnergia_v1").
--
-- Remote Leaderboards (servidor -> clientes), a cada Config.LeaderboardRefresh segundos,
-- quando alguém entra e quando sai uma descoberta global:
--   { mural = { { name, heroName, rarity, time } },          -- mais recente primeiro
--     discoverers = { { name, value } }, energy = { { name, value } } }  -- top Config.LeaderboardSize
--
-- No Studio sem acesso às APIs, tudo fica só na memória.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)

type Entry = { name: string, value: number }
type MuralEntry = { name: string, heroName: string, rarity: string, time: number }

local LeaderboardService = {}

local useMemory = false
local muralStore: DataStore? = nil
local discoverersStore: OrderedDataStore? = nil
local energyStore: OrderedDataStore? = nil

local memoryMural: { MuralEntry } = {}
local memoryDiscoverers: { [number]: number } = {}
local memoryEnergy: { [number]: number } = {}
local nameCache: { [number]: string } = {}

local snapshot = { mural = {} :: { MuralEntry }, discoverers = {} :: { Entry }, energy = {} :: { Entry } }
local remote: RemoteEvent

local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and name then name else `Jogador {userId}`
	nameCache[userId] = result
	return result
end

local function topFromMemory(values: { [number]: number }): { Entry }
	local list = {}
	for userId, value in values do
		table.insert(list, { userId = userId, value = value })
	end
	table.sort(list, function(a, b)
		return a.value > b.value
	end)
	local result = {}
	for i = 1, math.min(#list, Config.LeaderboardSize) do
		table.insert(result, { name = nameOf(list[i].userId), value = list[i].value })
	end
	return result
end

local function topFromStore(store: OrderedDataStore): { Entry }
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, Config.LeaderboardSize)
	end)
	if not ok then
		return {}
	end
	local result = {}
	for _, item in (pages :: DataStorePages):GetCurrentPage() do
		table.insert(result, { name = nameOf(tonumber(item.key) or 0), value = item.value })
	end
	return result
end

local function refresh()
	if useMemory then
		snapshot.mural = memoryMural
		snapshot.discoverers = topFromMemory(memoryDiscoverers)
		snapshot.energy = topFromMemory(memoryEnergy)
	else
		local ok, mural = pcall(function()
			return (muralStore :: DataStore):GetAsync("mural")
		end)
		if ok and type(mural) == "table" then
			snapshot.mural = mural
		end
		snapshot.discoverers = topFromStore(discoverersStore :: OrderedDataStore)
		snapshot.energy = topFromStore(energyStore :: OrderedDataStore)
	end
	remote:FireAllClients(snapshot)
end

-- Salva a Energia total do jogador no ranking (só número inteiro).
local function saveEnergy(player: Player)
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	local value = math.floor(data.stats.totalEnergy)
	if useMemory then
		memoryEnergy[player.UserId] = value
		return
	end
	pcall(function()
		(energyStore :: OrderedDataStore):SetAsync(tostring(player.UserId), value)
	end)
end

-- Chamado pelo DiscoveryService quando alguém é o primeiro do mundo a criar um herói.
function LeaderboardService.RecordFirstDiscovery(player: Player, heroName: string, rarity: string)
	local entry: MuralEntry = { name = player.Name, heroName = heroName, rarity = rarity, time = os.time() }

	local function addTo(list: { MuralEntry }): { MuralEntry }
		table.insert(list, 1, entry)
		while #list > Config.WallSize do
			table.remove(list)
		end
		return list
	end

	if useMemory then
		addTo(memoryMural)
		memoryDiscoverers[player.UserId] = (memoryDiscoverers[player.UserId] or 0) + 1
	else
		pcall(function()
			(muralStore :: DataStore):UpdateAsync("mural", function(old: any)
				return addTo(if type(old) == "table" then old else {})
			end)
		end)
		pcall(function()
			(discoverersStore :: OrderedDataStore):IncrementAsync(tostring(player.UserId), 1)
		end)
	end
	task.spawn(refresh)
end

-- Quando chega um anúncio global de outro servidor, atualiza o mural deste.
function LeaderboardService.RefreshSoon()
	task.delay(2, refresh)
end

function LeaderboardService.Init()
	remote = Remotes.Get(Remotes.Names.Leaderboards)
	local ok = pcall(function()
		muralStore = DataStoreService:GetDataStore("Mural_v1")
		discoverersStore = DataStoreService:GetOrderedDataStore("RankingDescobertas_v1")
		energyStore = DataStoreService:GetOrderedDataStore("RankingEnergia_v1")
		if RunService:IsStudio() then
			(muralStore :: DataStore):GetAsync("teste_de_acesso")
		end
	end)
	if not ok then
		useMemory = true
		warn("[LeaderboardService] Sem acesso ao DataStore: rankings e mural só na memória (teste)")
	end
end

function LeaderboardService.Start()
	DataService.PlayerLoaded:Connect(function(player)
		saveEnergy(player)
		remote:FireClient(player, snapshot)
	end)
	Players.PlayerRemoving:Connect(saveEnergy)

	task.spawn(function()
		refresh()
		while true do
			task.wait(Config.LeaderboardRefresh)
			for _, player in Players:GetPlayers() do
				saveEnergy(player)
			end
			refresh()
		end
	end)
end

return LeaderboardService
