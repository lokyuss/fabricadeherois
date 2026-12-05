--!strict
-- Game passes, produtos de desenvolvedor (Robux) e a loja de Gemas. Fase 3.
--
-- Regras:
-- - Nada que se compra (com Robux ou Gemas) dá a primeira descoberta de um herói.
-- - Dica de fusão só revela heróis que alguém no mundo já descobriu e que o jogador
--   ainda não tem, não descobriu e não recebeu como dica.
-- - Os ids ficam em Config.GamePasses e Config.Products. Id 0 = ainda não criado.
--
-- Game passes (o Roblox é quem manda; o perfil guarda uma cópia em data.passes,
-- conferida toda vez que o jogador entra e atualizada na hora quando ele compra):
--   EnergiaX2        Energia 2x (EconomyService.GetMultiplier)
--   AutoTreino       treina sozinho perto de um ponto de treino aberto
--   EspacoExtra      +1 espaço de herói (Config.HeroSlots)
--   VIP              +20% de Gemas e atributo "VIP" no Player (para a tag no chat/nome)
--   FusaoSegura      fusão inválida devolve tudo (FusionService)
--   CacadorDeViloes  recompensa da invasão em dobro (InvasionService)
--
-- Produtos (ProcessReceipt): GemasP/M/G, Energia, Dica, Boost.
-- A compra só é confirmada ao Roblox depois que a entrega foi salva no perfil
-- (data.purchaseIds), então ela nunca é entregue duas vezes nem perdida.
--
-- Remotes (contrato em docs/PLANO-DA-DUPLA.md):
--   UseGems    cliente -> servidor: item: "Dica" | "Boost"
--   ShopResult servidor -> cliente: { item, ok, reason?, heroId?, heroName?, amount? }
--
-- O cliente abre a janela de compra do Roblox direto
-- (MarketplaceService:PromptGamePassPurchase / PromptProductPurchase com os ids do Config).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Fusions = require(ServerStorage.ServerData.Fusions)
local DataService = require(script.Parent.DataService)
local DiscoveryService = require(script.Parent.DiscoveryService)
local EconomyService = require(script.Parent.EconomyService)
local RateLimiter = require(script.Parent.Parent.util.RateLimiter)

type ProfileData = any

-- O que uma compra entrega: aplicar(d) altera o perfil e result vai para o ShopResult.
type Grant = { apply: (d: ProfileData) -> (), result: { [string]: any } }

local MonetizationService = {}

local limiter = RateLimiter.new(2)
local busy: { [Player]: boolean } = {} -- uma compra com Gemas por vez (a Dica espera o DataStore)
local shopResult: RemoteEvent

local passKeyById: { [number]: string } = {}
local productKeyById: { [number]: string } = {}

local function hasPass(data: ProfileData, passKey: string): boolean
	return table.find(data.passes, passKey) ~= nil
end

function MonetizationService.HasPass(player: Player, passKey: string): boolean
	local data = DataService.Get(player)
	return data ~= nil and hasPass(data, passKey)
end

local function refreshVipAttribute(player: Player)
	player:SetAttribute("VIP", MonetizationService.HasPass(player, "VIP"))
end

local function setPass(player: Player, passKey: string, owned: boolean)
	DataService.Update(player, function(d)
		local index = table.find(d.passes, passKey)
		if owned and index == nil then
			table.insert(d.passes, passKey)
		elseif not owned and index ~= nil then
			table.remove(d.passes, index)
		end
	end)
	refreshVipAttribute(player)
end

-- Confere no Roblox os passes do jogador. Se a consulta falhar, mantém a cópia do perfil.
-- Passes com id 0 (ainda não criados) também ficam como estão (no Studio, o DevTools liga e desliga).
local function checkPasses(player: Player)
	for passKey, passId in Config.GamePasses :: { [string]: number } do
		if passId == 0 then
			continue
		end
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok then
			setPass(player, passKey, owns == true)
		else
			warn(`[MonetizationService] Não foi possível conferir o passe {passKey} de {player.Name}: {owns}`)
		end
	end
	refreshVipAttribute(player)
end

-- Sorteia um herói para a Dica. Pode demorar (consulta o registro de descobertas).
local function pickHint(player: Player): string?
	local data = DataService.Get(player)
	if data == nil then
		return nil
	end
	local candidates = {}
	for heroId in Fusions.HeroesById do
		if (data.heroes[heroId] or 0) > 0 then
			continue
		end
		if table.find(data.discoveries, heroId) or table.find(data.hints, heroId) then
			continue
		end
		local hero = Fusions.HeroesById[heroId]
		if (hero.batch or 1) > Config.ActiveHeroBatch then
			continue -- lote ainda não lançado
		end
		if hero.side ~= nil and hero.side ~= data.side then
			continue -- exclusivo do outro lado: a dica não serviria
		end
		table.insert(candidates, heroId)
	end
	-- Embaralha e pega o primeiro que alguém no mundo já descobriu.
	for i = #candidates, 2, -1 do
		local j = math.random(i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end
	for _, heroId in candidates do
		if DiscoveryService.GetDiscoverer(heroId) ~= nil then
			return heroId
		end
	end
	return nil
end

local function hintGrant(heroId: string, item: string): Grant
	local hero = Fusions.HeroesById[heroId]
	local heroName = if hero then hero.name else heroId
	return {
		apply = function(d)
			if table.find(d.hints, heroId) == nil then
				table.insert(d.hints, heroId)
			end
		end,
		result = { item = item, ok = true, heroId = heroId, heroName = heroName },
	}
end

local function boostGrant(item: string): Grant
	return {
		apply = function(d)
			d.boostEndsAt = math.max(d.boostEndsAt, os.time()) + Config.BoostDuration
		end,
		result = { item = item, ok = true, amount = Config.BoostDuration },
	}
end

-- Monta a entrega de um produto de Robux. nil = não dá para entregar agora (tenta de novo depois).
local function buildProductGrant(player: Player, productKey: string): Grant?
	local data = DataService.Get(player)
	if data == nil then
		return nil
	end

	local gemPack = (Config.GemPacks :: { [string]: number })[productKey]
	if gemPack then
		local amount = Config.GemsWithVip(gemPack, hasPass(data, "VIP"))
		return {
			apply = function(d)
				d.gems += amount
			end,
			result = { item = productKey, ok = true, amount = amount },
		}
	elseif productKey == "Energia" then
		local amount = Config.EnergyPackAmount(data.rebirths)
		return {
			apply = function(d)
				d.energy += amount
				d.stats.totalEnergy += amount
			end,
			result = { item = productKey, ok = true, amount = amount },
		}
	elseif productKey == "Boost" then
		return boostGrant(productKey)
	elseif productKey == "Dica" then
		local heroId = pickHint(player)
		if heroId then
			return hintGrant(heroId, productKey)
		end
		-- Nada para revelar: o jogador não pode perder os Robux, então ganha Gemas.
		local amount = Config.GemsWithVip(Config.HintFallbackGems, hasPass(data, "VIP"))
		return {
			apply = function(d)
				d.gems += amount
			end,
			result = { item = productKey, ok = true, reason = "noHint", amount = amount },
		}
	end
	return nil
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- entrega quando ele voltar
	end

	-- Espera o perfil carregar (a compra pode chegar logo que ele entra).
	local waited = 0
	while not DataService.IsLoaded(player) and player.Parent == Players and waited < 30 do
		waited += task.wait(0.5)
	end
	local data = DataService.Get(player)
	if data == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local productKey = productKeyById[receipt.ProductId]
	if productKey == nil then
		warn(`[MonetizationService] Produto desconhecido {receipt.ProductId}: confira os ids no Config`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseId = tostring(receipt.PurchaseId)
	if table.find(data.purchaseIds, purchaseId) == nil then
		local maybeGrant = buildProductGrant(player, productKey)
		if maybeGrant == nil or not DataService.IsLoaded(player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local grant: Grant = maybeGrant
		local applied = DataService.Update(player, function(d)
			grant.apply(d)
			table.insert(d.purchaseIds, purchaseId)
			while #d.purchaseIds > Config.PurchaseIdCacheSize do
				table.remove(d.purchaseIds, 1)
			end
		end)
		if not applied then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		shopResult:FireClient(player, grant.result)
		print(`[MonetizationService] {player.Name} comprou {productKey}`)
	end

	local saved = DataService.WaitForSave(player, function(savedData)
		return table.find(savedData.purchaseIds, purchaseId) ~= nil
	end)
	return if saved
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Loja de Gemas: "Dica" ou "Boost".
local function onUseGems(player: Player, item: unknown)
	if not limiter:Allow(player) or busy[player] then
		return
	end
	if item ~= "Dica" and item ~= "Boost" then
		return
	end
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	local cost = if item == "Dica" then Config.HintGemCost else Config.BoostGemCost
	if data.gems < cost then
		shopResult:FireClient(player, { item = item, ok = false, reason = "noGems" })
		return
	end

	busy[player] = true
	local grant: Grant
	if item == "Dica" then
		local heroId = pickHint(player)
		if heroId == nil then
			busy[player] = nil
			shopResult:FireClient(player, { item = item, ok = false, reason = "noHint" })
			return
		end
		grant = hintGrant(heroId, item)
	else
		grant = boostGrant(item)
	end

	-- Confere o saldo de novo: a Dica pode ter demorado.
	local current = DataService.Get(player)
	if current and current.gems >= cost then
		DataService.Update(player, function(d)
			d.gems -= cost
			grant.apply(d)
		end)
		shopResult:FireClient(player, grant.result)
	end
	busy[player] = nil
end

-- Auto-treino: a cada segundo, quem tem o passe e está perto de um ponto de treino aberto treina.
local function autoTrainLoop()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			local data = DataService.Get(player)
			if data and hasPass(data, "AutoTreino") and EconomyService.IsNearTrainPoint(player) then
				local amount = Config.BaseEnergyPerTrain
					* Config.AutoTrainPerSecond
					* EconomyService.GetMultiplier(player)
				EconomyService.AddEnergy(player, amount)
			end
		end
	end
end

-- Só no Studio (DevTools): liga/desliga um passe sem comprar.
function MonetizationService.DevTogglePass(player: Player, passKey: string)
	if not RunService:IsStudio() or (Config.GamePasses :: any)[passKey] == nil then
		return
	end
	local owned = MonetizationService.HasPass(player, passKey)
	setPass(player, passKey, not owned)
	print(`[MonetizationService] (teste) passe {passKey}: {if owned then "desligado" else "ligado"}`)
end

-- Só no Studio (DevTools): entrega um produto como se tivesse sido comprado.
function MonetizationService.DevGrantProduct(player: Player, productKey: string)
	if not RunService:IsStudio() or (Config.Products :: any)[productKey] == nil then
		return
	end
	local grant = buildProductGrant(player, productKey)
	if grant then
		DataService.Update(player, grant.apply)
		shopResult:FireClient(player, grant.result)
		print(`[MonetizationService] (teste) produto {productKey} entregue`)
	end
end

function MonetizationService.Init()
	shopResult = Remotes.Get(Remotes.Names.ShopResult)
	for passKey, passId in Config.GamePasses :: { [string]: number } do
		if passId ~= 0 then
			passKeyById[passId] = passKey
		end
	end
	for productKey, productId in Config.Products :: { [string]: number } do
		if productId ~= 0 then
			productKeyById[productId] = productKey
		end
	end
end

function MonetizationService.Start()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local passKey = passKeyById[passId]
		if purchased and passKey then
			setPass(player, passKey, true)
			shopResult:FireClient(player, { item = passKey, ok = true })
			print(`[MonetizationService] {player.Name} comprou o passe {passKey}`)
		end
	end)

	DataService.PlayerLoaded:Connect(function(player)
		task.spawn(checkPasses, player)
	end)
	for _, player in Players:GetPlayers() do
		if DataService.IsLoaded(player) then
			task.spawn(checkPasses, player)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)

	Remotes.Get(Remotes.Names.UseGems).OnServerEvent:Connect(onUseGems)
	task.spawn(autoTrainLoop)
end

return MonetizationService
