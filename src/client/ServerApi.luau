--!strict
-- Pedidos do cliente para o servidor. Os controllers usam só isto, nunca os Remotes direto.
-- O cliente só pede: quem decide se dá certo e quanto vale é o servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevFlags = require(script.Parent.DevFlags)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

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

return ServerApi
