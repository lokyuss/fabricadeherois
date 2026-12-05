--!strict
-- Energia, Gemas e compras.
--
-- Remotes (contrato em docs/PLANO-DA-DUPLA.md):
--   Train    cliente -> servidor, sem dados: o jogador treinou (clique)
--   BuyPower cliente -> servidor, powerId: string: comprar um poder base
--
-- Para os outros serviços:
--   EconomyService.GetMultiplier(player) -> multiplicador total de ganho
--   EconomyService.AddEnergy(player, amount)
--   EconomyService.SpendEnergy(player, amount) -> true se tinha saldo e gastou
--   EconomyService.IsNearTrainPoint(player) -> true se está perto de um ponto de treino aberto

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Powers = require(ReplicatedStorage.Shared.data.Powers)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Fusions = require(ServerStorage.ServerData.Fusions)
local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.Parent.util.RateLimiter)
local RetentionService = require(script.Parent.RetentionService)

local EconomyService = {}

local limiter = RateLimiter.new(Config.MaxRequestsPerSecond)
local warnedNoTrainPoint = false

-- Multiplicador total: heróis equipados (somados) x rebirths x game pass Energia 2x x Boost x lado Herói.
function EconomyService.GetMultiplier(player: Player): number
	local data = DataService.Get(player)
	if data == nil then
		return 1
	end

	local heroBonus = 1
	for _, heroId in data.equipped do
		local hero = Fusions.HeroesById[heroId]
		if hero then
			heroBonus += (Config.RarityMultiplier :: any)[hero.rarity] - 1
		end
	end

	local rebirthBonus = Config.RebirthMultiplier ^ data.rebirths

	local passBonus = if table.find(data.passes, "EnergiaX2") then Config.EnergyPassMultiplier else 1
	local boostBonus = if data.boostEndsAt > os.time() then Config.BoostMultiplier else 1

	local sideBonus = if data.side == "Heroi" then Config.HeroSideMultiplier else 1

	return heroBonus * rebirthBonus * passBonus * boostBonus * sideBonus
end

function EconomyService.AddEnergy(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	DataService.Update(player, function(data)
		data.energy += amount
		data.stats.totalEnergy += amount
	end)
end

function EconomyService.SpendEnergy(player: Player, amount: number): boolean
	local data = DataService.Get(player)
	if data == nil or amount < 0 or data.energy < amount then
		return false
	end
	DataService.Update(player, function(d)
		d.energy -= amount
	end)
	return true
end

-- Todos os TrainPoint do mapa (Workspace > ZonaN > TrainPoint), com o número da zona.
local function getTrainPoints(): { { part: BasePart, zone: number } }
	local points = {}
	for _, child in Workspace:GetChildren() do
		local zone = tonumber(string.match(child.Name, "^Zona(%d+)$"))
		if child:IsA("Folder") and zone then
			local point = child:FindFirstChild("TrainPoint")
			if point and point:IsA("BasePart") then
				table.insert(points, { part = point, zone = zone })
			end
		end
	end
	return points
end

-- O jogador precisa estar perto de um TrainPoint. Enquanto o mapa não tiver
-- nenhum TrainPoint, o treino vale em qualquer lugar (para testes).
function EconomyService.IsNearTrainPoint(player: Player): boolean
	local points = getTrainPoints()
	if #points == 0 then
		if not warnedNoTrainPoint then
			warnedNoTrainPoint = true
			warn("[EconomyService] Nenhum Workspace > Zona1 > TrainPoint no mapa: treino liberado em qualquer lugar")
		end
		return true
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local data = DataService.Get(player)
	local maxZone = if data then data.maxZone else 1
	for _, entry in points do
		local point = entry.part
		if entry.zone > maxZone then
			continue -- treino de zona ainda fechada não vale
		end
		-- Distância até a superfície da peça (não até o centro), para peças grandes funcionarem.
		local localPos = point.CFrame:PointToObjectSpace(root.Position)
		local half = point.Size / 2
		local closest = Vector3.new(
			math.clamp(localPos.X, -half.X, half.X),
			math.clamp(localPos.Y, -half.Y, half.Y),
			math.clamp(localPos.Z, -half.Z, half.Z)
		)
		if (localPos - closest).Magnitude <= Config.TrainRange then
			return true
		end
	end
	return false
end

local function onTrain(player: Player)
	if not limiter:Allow(player) then
		return
	end
	if not DataService.IsLoaded(player) or not EconomyService.IsNearTrainPoint(player) then
		return
	end
	EconomyService.AddEnergy(player, Config.BaseEnergyPerTrain * EconomyService.GetMultiplier(player))
	RetentionService.AddProgress(player, "train", 1)
end

local function onBuyPower(player: Player, powerId: unknown)
	if not limiter:Allow(player) then
		return
	end
	if typeof(powerId) ~= "string" then
		return
	end
	local power = Powers[powerId]
	local data = DataService.Get(player)
	if power == nil or data == nil then
		return
	end
	if power.zone > data.maxZone then
		return -- zona ainda não liberada
	end
	if not EconomyService.SpendEnergy(player, power.price) then
		return -- Energia insuficiente
	end
	DataService.Update(player, function(d)
		d.powers[power.id] = (d.powers[power.id] or 0) + 1
	end)
	RetentionService.AddProgress(player, "buy", 1)
end

function EconomyService.Init() end

function EconomyService.Start()
	Remotes.Get(Remotes.Names.Train).OnServerEvent:Connect(onTrain)
	Remotes.Get(Remotes.Names.BuyPower).OnServerEvent:Connect(onBuyPower)
end

return EconomyService
