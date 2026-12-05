--!strict
-- Últimos dados do jogador que chegaram do servidor (só para mostrar na tela).
-- Quem alimenta: o Remote DataChanged, ou o FakeServer quando DevFlags.UseFakeServer = true.
--
-- Uso:
--   PlayerState.Get()                                   -> dados atuais ou nil
--   PlayerState.Changed:Connect(function(new, old) end) -> old é nil na primeira vez

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevFlags = require(script.Parent.DevFlags)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

-- Formato do contrato (docs/PLANO-DA-DUPLA.md).
export type PlayerData = {
	energy: number,
	gems: number,
	fragments: number,
	powers: { [string]: number },
	heroes: { [string]: number },
	equipped: { string },
	rebirths: number,
	discoveries: { string },
}

local PlayerState = {}

local current: PlayerData? = nil
local changedEvent = Instance.new("BindableEvent")

-- Dispara com (novos, antigos) sempre que chegam dados novos.
PlayerState.Changed = changedEvent.Event

function PlayerState.Get(): PlayerData?
	return current
end

local function onData(newData: any)
	if type(newData) ~= "table" then
		return
	end
	local old = current
	current = newData :: PlayerData
	changedEvent:Fire(newData, old)
end

if DevFlags.FakeServerActive then
	local FakeServer = require(script.Parent.FakeServer)
	FakeServer.Subscribe(onData)
else
	task.spawn(function()
		-- Espera o servidor criar o Remote. Eventos que chegarem antes ficam na fila do Roblox.
		local dataChanged = Remotes.Get(Remotes.Names.DataChanged)
		dataChanged.OnClientEvent:Connect(onData)
	end)
end

return PlayerState
