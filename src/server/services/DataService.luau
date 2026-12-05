--!strict
-- Salva e carrega o perfil de cada jogador.
-- Usa o ProfileStore (src/server/packages), que trava a sessão para o perfil não
-- ser aberto em dois servidores ao mesmo tempo e salva sozinho de tempos em tempos.
--
-- Como os outros serviços usam:
--   DataService.Get(player)            -> dados do perfil (só leitura) ou nil
--   DataService.Update(player, fn)     -> altera os dados dentro de fn e avisa o cliente
--   DataService.PlayerLoaded:Connect(function(player) ... end)
--   DataService.WaitForSave(player, check) -> true quando um salvamento confirmado passa no check
--
-- No Studio sem "Acesso às APIs" ligado, o ProfileStore usa um banco de teste
-- (os dados somem ao fechar o teste). Com o acesso ligado, salva de verdade.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ProfileStore = require(script.Parent.Parent.packages.ProfileStore) :: any
local ProfileTemplate = require(script.Parent.Parent.data.ProfileTemplate)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Config = require(ReplicatedStorage.Shared.data.Config)
local Fusions = require(ServerStorage.ServerData.Fusions)

type ProfileData = ProfileTemplate.ProfileData

-- Mudar este nome começa um banco de dados novo (todo mundo volta do zero).
local STORE_NAME = "PlayerData_v1"

local DataService = {}

local store: any = nil
local profiles: { [Player]: any } = {}
local dataChanged: RemoteEvent
local loadedEvent = Instance.new("BindableEvent")

-- Dispara quando o perfil de um jogador termina de carregar: (player)
DataService.PlayerLoaded = loadedEvent.Event

-- O que o cliente recebe pelo Remote DataChanged (contrato em docs/PLANO-DA-DUPLA.md).
-- Nome e raridade só dos heróis que o jogador tem ou já descobriu (nunca a lista toda,
-- que é segredo). Assim a tela mostra o nome certo mesmo depois de sair e voltar.
local function heroInfoFor(data: ProfileData): { [string]: { name: string, rarity: string, side: string? } }
	local info = {}
	local function add(heroId: string)
		local hero = Fusions.HeroesById[heroId]
		if hero then
			info[heroId] = { name = hero.name, rarity = hero.rarity, side = hero.side }
		end
	end
	for heroId in data.heroes do
		add(heroId)
	end
	for _, heroId in data.discoveries do
		add(heroId)
	end
	for _, heroId in data.hints do
		add(heroId)
	end
	return info
end

-- Receitas reveladas por Dica de fusão: heroId -> { ingredients, condition? }.
-- São as únicas receitas que o cliente recebe sem ter descoberto (o jogador pagou por elas).
local function hintsFor(data: ProfileData): { [string]: { ingredients: { string }, condition: string? } }
	local hints = {}
	for _, heroId in data.hints do
		local hero = Fusions.HeroesById[heroId]
		local ingredients = Fusions.IngredientsFor(heroId)
		if hero and ingredients then
			hints[heroId] = { ingredients = ingredients, condition = hero.condition }
		end
	end
	return hints
end

-- Quantos heróis existem no jogo agora (lotes lançados), por raridade e no total.
-- Só números: serve para o Caderno de Fusões mostrar as silhuetas "???" sem revelar nada.
local function countHeroes(): { total: number, byRarity: { [string]: number } }
	local byRarity: { [string]: number } = {}
	local total = 0
	for _, hero in Fusions.HeroesById do
		if (hero.batch or 1) <= Config.ActiveHeroBatch then
			total += 1
			byRarity[hero.rarity] = (byRarity[hero.rarity] or 0) + 1
		end
	end
	return { total = total, byRarity = byRarity }
end

-- Outros serviços podem acrescentar campos ao DataChanged sem o DataService depender deles.
local viewExtenders: { (data: ProfileData, view: { [string]: any }) -> () } = {}

function DataService.ExtendClientView(extender: (data: ProfileData, view: { [string]: any }) -> ())
	table.insert(viewExtenders, extender)
end

local function clientView(data: ProfileData)
	local view: { [string]: any } = {
		energy = data.energy,
		gems = data.gems,
		fragments = data.fragments,
		powers = data.powers,
		heroes = data.heroes,
		equipped = data.equipped,
		rebirths = data.rebirths,
		discoveries = data.discoveries,
		maxZone = data.maxZone,
		heroInfo = heroInfoFor(data),
		side = data.side,
		heroCount = countHeroes(),
		passes = data.passes,
		boostEndsAt = data.boostEndsAt,
		hints = hintsFor(data),
	}
	for _, extender in viewExtenders do
		extender(data, view)
	end
	return view
end

function DataService.IsLoaded(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile:IsActive()
end

-- Dados do jogador, ou nil se ainda não carregou. Para alterar, use Update.
function DataService.Get(player: Player): ProfileData?
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

-- Manda os dados atuais para o cliente do jogador.
function DataService.Push(player: Player)
	local data = DataService.Get(player)
	if data then
		dataChanged:FireClient(player, clientView(data))
	end
end

-- Altera os dados do jogador e avisa o cliente. Retorna false se o perfil não estiver carregado.
function DataService.Update(player: Player, change: (data: ProfileData) -> ()): boolean
	local data = DataService.Get(player)
	if data == nil then
		return false
	end
	change(data)
	DataService.Push(player)
	return true
end

-- Salva o perfil agora e espera até um salvamento confirmado passar no check
-- (recebe os dados salvos). Usado pelas compras de Robux: só confirmamos a compra
-- ao Roblox depois que a entrega está gravada. Retorna false se o perfil fechar antes.
function DataService.WaitForSave(player: Player, check: (savedData: any) -> boolean): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end
	if check(profile.LastSavedData) then
		return true
	end
	local done = false
	local connection = profile.OnAfterSave:Connect(function(savedData)
		if check(savedData) then
			done = true
		end
	end)
	profile:Save()
	while not done and profile:IsActive() do
		task.wait()
	end
	connection:Disconnect()
	return done
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		-- Para de tentar carregar se o jogador sair antes de terminar.
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		-- Outro servidor não liberou o perfil a tempo, ou o Roblox está com problema.
		player:Kick("Não foi possível carregar seus dados. Tente entrar de novo em alguns segundos.")
		return
	end

	profile:AddUserId(player.UserId) -- exigência de privacidade (GDPR)
	profile:Reconcile() -- completa o perfil com campos novos do modelo

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Seus dados foram abertos em outro servidor. Entre de novo.")
	end)

	if player.Parent ~= Players then
		-- O jogador saiu enquanto carregava.
		profile:EndSession()
		return
	end

	profiles[player] = profile
	print(`[DataService] Perfil de {player.Name} carregado (Energia: {profile.Data.energy})`)
	DataService.Push(player)
	loadedEvent:Fire(player)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile ~= nil then
		if profile:IsActive() then
			profile.Data.lastSeen = os.time() -- para o ganho offline
		end
		profile:EndSession() -- salva e libera o perfil
	end
	profiles[player] = nil
end

function DataService.Init()
	store = ProfileStore.New(STORE_NAME, ProfileTemplate)
	dataChanged = Remotes.Get(Remotes.Names.DataChanged)
end

function DataService.Start()
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Players.PlayerAdded:Connect(onPlayerAdded)
	-- Jogadores que entraram antes deste script rodar.
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService
