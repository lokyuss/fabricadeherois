--!strict
-- Coisas que fazem o jogador voltar: ganho offline, recompensa diária e missões do dia.
--
-- Remotes (contrato em docs/PLANO-DA-DUPLA.md):
--   ClaimDaily cliente -> servidor, sem dados: resgatar a recompensa diária
--   ClaimQuest cliente -> servidor, index: number: resgatar a missão concluída nessa posição
--   Rewards    servidor -> cliente:
--     { kind = "offline", energy, seconds }
--     { kind = "daily", day, gems?, energy?, boostSeconds? }
--     { kind = "quest", id, gems }
-- O estado (sequência, missões e progresso) vai no DataChanged (daily e quests).
--
-- Para os outros serviços:
--   RetentionService.AddProgress(player, kind, amount) -> avança as missões desse tipo
--
-- O dia vira à meia-noite de Brasília (Config.GameDay).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.Parent.util.RateLimiter)

type ProfileData = any
type Quest = { id: string, kind: string, goal: number, gems: number, text: string }

local RetentionService = {}

local limiter = RateLimiter.new(3)
local rewardsRemote: RemoteEvent
-- Carregados no Start (EconomyService e FusionService dependem deste módulo).
local EconomyService: any = nil

local questById: { [string]: Quest } = {}

local function today(): number
	return Config.GameDay(os.time())
end

-- Sorteia as missões do dia, sempre as mesmas para o mesmo jogador no mesmo dia.
local function rollQuests(player: Player, day: number): { { id: string, progress: number, claimed: boolean } }
	local pool = table.clone(Config.QuestPool :: { Quest })
	local rng = Random.new(player.UserId * 1000 + day)
	local list = {}
	for _ = 1, math.min(Config.QuestsPerDay, #pool) do
		local quest = table.remove(pool, rng:NextInteger(1, #pool)) :: Quest
		table.insert(list, { id = quest.id, progress = 0, claimed = false })
	end
	return list
end

-- Troca as missões se o dia virou. Chamar dentro de DataService.Update.
local function refreshQuests(player: Player, d: ProfileData)
	local day = today()
	if d.quests.day ~= day then
		d.quests = { day = day, list = rollQuests(player, day) }
	end
end

function RetentionService.AddProgress(player: Player, kind: string, amount: number)
	local data = DataService.Get(player)
	if data == nil or amount <= 0 then
		return
	end
	-- Só manda DataChanged se alguma missão desse tipo mudou de verdade.
	local needsUpdate = data.quests.day ~= today()
	if not needsUpdate then
		for _, entry in data.quests.list do
			local quest = questById[entry.id]
			if quest and quest.kind == kind and not entry.claimed and entry.progress < quest.goal then
				needsUpdate = true
				break
			end
		end
	end
	if not needsUpdate then
		return
	end
	DataService.Update(player, function(d)
		refreshQuests(player, d)
		for _, entry in d.quests.list do
			local quest = questById[entry.id]
			if quest and quest.kind == kind and not entry.claimed then
				entry.progress = math.min(entry.progress + amount, quest.goal)
			end
		end
	end)
end

-- Ganho offline ao entrar. Retorna a Energia dada (0 se não teve).
function RetentionService.GrantOffline(player: Player): number
	local data = DataService.Get(player)
	if data == nil then
		return 0
	end
	local now = os.time()
	local seconds = if data.lastSeen > 0 then now - data.lastSeen else 0
	seconds = math.min(seconds, Config.OfflineMaxHours * 3600)
	local energy = 0
	if seconds >= Config.OfflineMinMinutes * 60 then
		energy = math.floor(seconds * Config.OfflineEnergyPerSecond * EconomyService.GetMultiplier(player))
	end
	DataService.Update(player, function(d)
		d.lastSeen = now
		refreshQuests(player, d)
	end)
	if energy > 0 then
		EconomyService.AddEnergy(player, energy)
		rewardsRemote:FireClient(player, { kind = "offline", energy = energy, seconds = seconds })
		print(`[RetentionService] {player.Name} ganhou {energy} de Energia offline ({seconds} s)`)
	end
	return energy
end

local function onClaimDaily(player: Player)
	if not limiter:Allow(player) then
		return
	end
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	local day = today()
	if data.daily.lastDay == day then
		return -- já resgatou hoje
	end
	local streak = if data.daily.lastDay == day - 1 then data.daily.streak + 1 else 1
	local rewards = Config.DailyRewards :: { any }
	local index = (streak - 1) % #rewards + 1
	local reward = rewards[index]

	local result: { [string]: any } = { kind = "daily", day = index }
	local energy = 0
	if reward.energyFraction then
		energy = math.floor(Config.RebirthCost(data.rebirths) * reward.energyFraction)
		result.energy = energy
	end
	DataService.Update(player, function(d)
		d.daily = { lastDay = day, streak = streak }
		if reward.gems then
			d.gems += reward.gems
			result.gems = reward.gems
		end
		if reward.boostMinutes then
			local seconds = reward.boostMinutes * 60
			d.boostEndsAt = math.max(d.boostEndsAt, os.time()) + seconds
			result.boostSeconds = seconds
		end
	end)
	if energy > 0 then
		EconomyService.AddEnergy(player, energy)
	end
	rewardsRemote:FireClient(player, result)
	print(`[RetentionService] {player.Name} resgatou a diária (dia {index} da sequência, {streak} seguidos)`)
end

local function onClaimQuest(player: Player, index: unknown)
	if not limiter:Allow(player) or typeof(index) ~= "number" then
		return
	end
	local data = DataService.Get(player)
	if data == nil or data.quests.day ~= today() then
		return
	end
	local entry = data.quests.list[index]
	local quest = entry and questById[entry.id]
	if entry == nil or quest == nil or entry.claimed or entry.progress < quest.goal then
		return
	end
	DataService.Update(player, function(d)
		d.quests.list[index].claimed = true
		d.gems += quest.gems
	end)
	rewardsRemote:FireClient(player, { kind = "quest", id = quest.id, gems = quest.gems })
end

-- O que o cliente vê das missões e da diária (vai no DataChanged).
function RetentionService.ClientView(data: ProfileData)
	local day = today()
	local quests = {}
	if data.quests.day == day then
		for _, entry in data.quests.list do
			local quest = questById[entry.id]
			if quest then
				table.insert(quests, {
					id = quest.id,
					text = quest.text,
					goal = quest.goal,
					gems = quest.gems,
					progress = entry.progress,
					claimed = entry.claimed,
				})
			end
		end
	end
	local rewards = Config.DailyRewards :: { any }
	local continues = data.daily.lastDay == day - 1 or data.daily.lastDay == day
	local streak = if continues then data.daily.streak else 0
	return {
		daily = {
			claimedToday = data.daily.lastDay == day,
			streak = streak,
			-- Posição (1 a 7) da próxima recompensa (hoje, ou amanhã se já resgatou).
			nextDay = streak % #rewards + 1,
		},
		quests = quests,
	}
end

-- Só no Studio (DevTools): finge que o jogador ficou 1 hora fora e que o dia virou.
function RetentionService.DevSkipDay(player: Player)
	if not RunService:IsStudio() then
		return
	end
	DataService.Update(player, function(d)
		d.lastSeen = os.time() - 3600
		if d.daily.lastDay > 0 then
			d.daily.lastDay -= 1
		end
		d.quests.day -= 1
	end)
	RetentionService.GrantOffline(player)
	print("[RetentionService] (teste) 1 hora offline e um dia a mais")
end

function RetentionService.Init()
	rewardsRemote = Remotes.Get(Remotes.Names.Rewards)
	DataService.ExtendClientView(function(data, view)
		local extra = RetentionService.ClientView(data)
		view.daily = extra.daily
		view.quests = extra.quests
	end)
	for _, quest in Config.QuestPool :: { Quest } do
		questById[quest.id] = quest
	end
end

function RetentionService.Start()
	EconomyService = require(script.Parent.EconomyService) :: any
	local FusionService = require(script.Parent.FusionService) :: any

	FusionService.HeroCreated:Connect(function(player: Player, _hero: any, isNew: boolean)
		RetentionService.AddProgress(player, "fuse", 1)
		if isNew then
			RetentionService.AddProgress(player, "newHero", 1)
		end
	end)

	DataService.PlayerLoaded:Connect(function(player)
		RetentionService.GrantOffline(player)
	end)
	for _, player in Players:GetPlayers() do
		if DataService.IsLoaded(player) then
			task.spawn(RetentionService.GrantOffline, player)
		end
	end

	-- Guarda a hora de agora de tempos em tempos (se o servidor cair, o offline ainda conta certo).
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				DataService.Update(player, function(d)
					d.lastSeen = os.time()
				end)
			end
		end
	end)

	Remotes.Get(Remotes.Names.ClaimDaily).OnServerEvent:Connect(onClaimDaily)
	Remotes.Get(Remotes.Names.ClaimQuest).OnServerEvent:Connect(onClaimQuest)
end

return RetentionService
