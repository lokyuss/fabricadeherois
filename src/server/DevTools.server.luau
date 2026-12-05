--!strict
-- Atalho de teste do servidor: SÓ existe no Roblox Studio (no jogo publicado este
-- script sai na primeira linha e o Remote nem é criado).
-- Remote DevGiveEnergy: dá 10.000 de Energia para testar rebirth e compras caras.

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.services.DataService)

local remote = Instance.new("RemoteEvent")
remote.Name = "DevGiveEnergy"
remote.Parent = ReplicatedStorage

remote.OnServerEvent:Connect(function(player)
	DataService.Update(player, function(data)
		data.energy += 10_000
	end)
end)
