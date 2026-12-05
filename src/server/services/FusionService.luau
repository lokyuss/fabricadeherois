--!strict
-- Valida e executa fusões.
--
-- Remote Fuse (cliente -> servidor): ingredients: { string }, 2 ou 3 ids de poderes ou heróis.
-- Remote FuseResult (servidor -> cliente), sempre responde com:
--   { success = true,  heroId, heroName, rarity, isNew, fee }
--   { success = false, reason = "invalid",  fee, refunded = { ids devolvidos } }
--   { success = false, reason = "noEnergy", fee }      (nada foi gasto)
--   { success = false, reason = "missing" }            (não tem os ingredientes)
--
-- Regras:
-- - A taxa depende só dos ingredientes (Config), então não entrega se a receita existe.
-- - Combinação inválida (ou condição secreta não cumprida): gasta os ingredientes e a taxa,
--   devolve Config.FailedFusionRefund dos ingredientes, sorteados.
-- - Herói usado como ingrediente sai da lista de equipados se acabar.
-- - Herói exclusivo de um lado (hero.side): só funciona para quem escolheu esse lado;
--   para os outros é uma combinação inválida, como as falsas pistas.
-- - Vilão paga a taxa com desconto (Config.FeeForSide).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Powers = require(ReplicatedStorage.Shared.data.Powers)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Fusions = require(ServerStorage.ServerData.Fusions)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InvasionService = require(script.Parent.InvasionService)
local RateLimiter = require(script.Parent.Parent.util.RateLimiter)

type ProfileData = any
type Hero = Fusions.Hero

local FusionService = {}

local limiter = RateLimiter.new(3) -- fusões por segundo
local fuseResult: RemoteEvent
local heroCreatedEvent = Instance.new("BindableEvent")

-- Dispara a cada fusão que deu certo: (player, hero, isNewForPlayer).
-- O DiscoveryService usa para o registro global e os anúncios.
FusionService.HeroCreated = heroCreatedEvent.Event

local function ownedCount(data: ProfileData, id: string): number
	return data.powers[id] or data.heroes[id] or 0
end

local function removeOne(data: ProfileData, id: string)
	if data.powers[id] then
		data.powers[id] -= 1
		if data.powers[id] <= 0 then
			data.powers[id] = nil
		end
	elseif data.heroes[id] then
		data.heroes[id] -= 1
		if data.heroes[id] <= 0 then
			data.heroes[id] = nil
			local index = table.find(data.equipped, id)
			if index then
				table.remove(data.equipped, index)
			end
		end
	end
end

local function addOne(data: ProfileData, id: string)
	if Powers[id] then
		data.powers[id] = (data.powers[id] or 0) + 1
	else
		data.heroes[id] = (data.heroes[id] or 0) + 1
	end
end

-- Taxa só pelos ingredientes. nil se algum id não existe.
function FusionService.FeeFor(ingredients: { string }): number?
	local fee = 0
	for _, id in ingredients do
		local power = Powers[id]
		local hero = Fusions.HeroesById[id]
		if power then
			fee += math.ceil(power.price * Config.PowerFeeFraction)
		elseif hero then
			fee += (Config.FusionFee :: any)[hero.rarity]
		else
			return nil
		end
	end
	return fee
end

local function isMadrugada(): boolean
	local hourUtc = (os.date("!*t") :: any).hour
	local hourBrasilia = (hourUtc - 3) % 24
	return hourBrasilia < 6
end

local function conditionMet(hero: Hero, data: ProfileData): boolean
	if (hero.batch or 1) > Config.ActiveHeroBatch then
		return false -- lote ainda não lançado
	end
	if hero.side ~= nil and data.side ~= hero.side then
		return false
	end
	if hero.condition == "Madrugada" then
		return isMadrugada()
	elseif hero.condition == "Invasao" then
		return InvasionService.IsActive()
	end
	return true
end

-- Confere formato: lista com 2 ou 3 textos.
local function parseIngredients(value: unknown): { string }?
	if typeof(value) ~= "table" then
		return nil
	end
	local list = value :: { any }
	local count = #list
	if count < 2 or count > 3 then
		return nil
	end
	local ingredients = {}
	for i = 1, count do
		if typeof(list[i]) ~= "string" then
			return nil
		end
		table.insert(ingredients, list[i])
	end
	return ingredients
end

local function onFuse(player: Player, value: unknown)
	if not limiter:Allow(player) then
		return
	end
	local ingredients = parseIngredients(value)
	local data = DataService.Get(player)
	if ingredients == nil or data == nil then
		return
	end

	-- O jogador tem tudo? (o mesmo id duas vezes exige 2 unidades)
	local needed: { [string]: number } = {}
	for _, id in ingredients do
		needed[id] = (needed[id] or 0) + 1
	end
	for id, amount in needed do
		if ownedCount(data, id) < amount then
			fuseResult:FireClient(player, { success = false, reason = "missing" })
			return
		end
	end

	local baseFee = FusionService.FeeFor(ingredients)
	if baseFee == nil then
		fuseResult:FireClient(player, { success = false, reason = "missing" })
		return
	end
	local fee = Config.FeeForSide(baseFee, data.side)
	if not EconomyService.SpendEnergy(player, fee) then
		fuseResult:FireClient(player, { success = false, reason = "noEnergy", fee = fee })
		return
	end

	local hero = Fusions.Recipes[Fusions.KeyFor(ingredients)]
	local works = hero ~= nil and conditionMet(hero, data)

	if not works then
		-- Gasta os ingredientes e devolve uma parte, sorteada.
		local refunded = {}
		local shuffled = table.clone(ingredients)
		for i = #shuffled, 2, -1 do
			local j = math.random(i)
			shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
		end
		-- Game pass Fusão Segura: devolve todos os ingredientes (a taxa continua cobrada).
		local refundFraction = if table.find(data.passes, "FusaoSegura")
			then Config.SafeFusionRefund
			else Config.FailedFusionRefund
		local refundCount = math.floor(#ingredients * refundFraction)
		for i = 1, refundCount do
			table.insert(refunded, shuffled[i])
		end
		DataService.Update(player, function(d)
			for _, id in ingredients do
				removeOne(d, id)
			end
			for _, id in refunded do
				addOne(d, id)
			end
		end)
		fuseResult:FireClient(player, { success = false, reason = "invalid", fee = fee, refunded = refunded })
		return
	end

	local createdHero = hero :: Hero
	local isNew = table.find(data.discoveries, createdHero.id) == nil
	DataService.Update(player, function(d)
		for _, id in ingredients do
			removeOne(d, id)
		end
		d.heroes[createdHero.id] = (d.heroes[createdHero.id] or 0) + 1
		d.stats.fusions += 1
		if isNew then
			table.insert(d.discoveries, createdHero.id)
		end
	end)

	fuseResult:FireClient(player, {
		success = true,
		heroId = createdHero.id,
		heroName = createdHero.name,
		rarity = createdHero.rarity,
		isNew = isNew,
		fee = fee,
	})
	heroCreatedEvent:Fire(player, createdHero, isNew)
end

function FusionService.Init()
	fuseResult = Remotes.Get(Remotes.Names.FuseResult)
end

function FusionService.Start()
	Remotes.Get(Remotes.Names.Fuse).OnServerEvent:Connect(onFuse)
end

return FusionService
