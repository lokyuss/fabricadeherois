--!strict
-- Servidor de mentira, usado só quando DevFlags.UseFakeServer = true (e só no Studio).
-- Imita o EconomyService e o Remote DataChanged no formato exato do contrato
-- (docs/PLANO-DA-DUPLA.md), para testar as telas antes do servidor de verdade ficar pronto.
--
-- Este arquivo NÃO usa nenhum Remote: o servidor de verdade ainda não cria Train e BuyPower,
-- e o cliente travaria esperando por eles.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Powers = require(ReplicatedStorage.Shared.data.Powers)

type Listener = (data: any) -> ()

-- Só existe a loja da zona 1 por enquanto.
local SHOP_ZONE = 1
-- Atraso de mentira, para as telas não contarem com resposta instantânea.
local FAKE_LATENCY = 0.1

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

local listeners: { Listener } = {}
local windowStart = 0
local requestsInWindow = 0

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

-- Limite de pedidos por segundo, como o servidor de verdade vai fazer.
local function allowRequest(): boolean
	local now = os.clock()
	if now - windowStart >= 1 then
		windowStart = now
		requestsInWindow = 0
	end
	requestsInWindow += 1
	return requestsInWindow <= Config.MaxRequestsPerSecond
end

-- Equivale ao DataChanged:FireClient: manda uma cópia, como se tivesse passado pela rede.
local function push()
	for _, listener in listeners do
		task.spawn(listener, deepCopy(data))
	end
end

-- Usado pelo PlayerState no lugar do Remote DataChanged. Recebe os dados atuais logo em seguida.
function FakeServer.Subscribe(listener: Listener)
	table.insert(listeners, listener)
	task.defer(listener, deepCopy(data))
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
	if power == nil or power.zone ~= SHOP_ZONE then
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

return FakeServer
