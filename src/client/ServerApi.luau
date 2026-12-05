--!strict
-- Pedidos do cliente para o servidor e respostas dele. Os controllers usam só isto,
-- nunca os Remotes direto. O cliente só pede: quem decide se dá certo e quanto vale é o servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevFlags = require(script.Parent.DevFlags)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Listener = (payload: any) -> ()

local ServerApi = {}

local FakeServer: any = nil
if DevFlags.FakeServerActive then
	FakeServer = require(script.Parent.FakeServer)
end

-- Busca o Remote só na primeira vez que for usado (espera o servidor criar).
local remoteCache: { [string]: RemoteEvent } = {}
local function getRemote(name: string): RemoteEvent
	local remote = remoteCache[name]
	if remote == nil then
		remote = Remotes.Get(name)
		remoteCache[name] = remote
	end
	return remote
end

-- Liga um listener a um Remote servidor -> cliente sem travar quem chamou.
local function listenRemote(name: string?, listener: Listener)
	if name == nil then
		warn("[ServerApi] Remote ainda não existe em Remotes.luau; resposta desligada.")
		return
	end
	task.spawn(function()
		getRemote(name).OnClientEvent:Connect(function(payload)
			if type(payload) == "table" then
				listener(payload)
			end
		end)
	end)
end

function ServerApi.Train()
	if FakeServer then
		FakeServer.Train()
		return
	end
	getRemote(Remotes.Names.Train):FireServer()
end

function ServerApi.BuyPower(powerId: string)
	if FakeServer then
		FakeServer.BuyPower(powerId)
		return
	end
	getRemote(Remotes.Names.BuyPower):FireServer(powerId)
end

-- ingredients: 2 ou 3 ids de poderes ou heróis.
function ServerApi.Fuse(ingredients: { string })
	if FakeServer then
		FakeServer.Fuse(ingredients)
		return
	end
	getRemote(Remotes.Names.Fuse):FireServer(ingredients)
end

-- Resultado de cada fusão pedida (Remote FuseResult):
--   { success = true, heroId, heroName, rarity, isNew, fee }
--   { success = false, reason = "invalid" | "noEnergy" | "missing", fee?, refunded? }
function ServerApi.OnFuseResult(listener: Listener)
	if FakeServer then
		FakeServer.SubscribeFuseResult(listener)
		return
	end
	-- FuseResult entra em Remotes.luau com o FusionService do Davyd (branch fusao).
	listenRemote((Remotes.Names :: any).FuseResult, listener)
end

-- Anúncios de descoberta (Remote Discovery): { kind = "global" | "server", heroId, heroName, rarity, playerName }
function ServerApi.OnDiscovery(listener: Listener)
	if FakeServer then
		FakeServer.SubscribeDiscovery(listener)
		return
	end
	listenRemote(Remotes.Names.Discovery, listener)
end

return ServerApi
