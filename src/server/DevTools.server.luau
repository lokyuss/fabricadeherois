--!strict
-- Atalho de teste do servidor: SÓ existe no Roblox Studio (no jogo publicado este
-- script sai na primeira linha e o Remote nem é criado).
-- Remote DevGiveEnergy: dá 10.000 de Energia para testar rebirth e compras caras.
-- Remote DevTogglePass (passKey): liga/desliga um game pass sem comprar.
-- Remote DevGrantProduct (productKey): entrega um produto de Robux como se tivesse comprado.
-- Remote DevSkipDay: finge 1 hora offline e um dia a mais (diária e missões).

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.services.DataService)
local MonetizationService = require(script.Parent.services.MonetizationService)
local RetentionService = require(script.Parent.services.RetentionService)

local remote = Instance.new("RemoteEvent")
remote.Name = "DevGiveEnergy"
remote.Parent = ReplicatedStorage

remote.OnServerEvent:Connect(function(player)
	DataService.Update(player, function(data)
		data.energy += 10_000
	end)
end)

local togglePass = Instance.new("RemoteEvent")
togglePass.Name = "DevTogglePass"
togglePass.Parent = ReplicatedStorage
togglePass.OnServerEvent:Connect(function(player, passKey)
	if typeof(passKey) == "string" then
		MonetizationService.DevTogglePass(player, passKey)
	end
end)

local grantProduct = Instance.new("RemoteEvent")
grantProduct.Name = "DevGrantProduct"
grantProduct.Parent = ReplicatedStorage
grantProduct.OnServerEvent:Connect(function(player, productKey)
	if typeof(productKey) == "string" then
		MonetizationService.DevGrantProduct(player, productKey)
	end
end)

local skipDay = Instance.new("RemoteEvent")
skipDay.Name = "DevSkipDay"
skipDay.Parent = ReplicatedStorage
skipDay.OnServerEvent:Connect(function(player)
	RetentionService.DevSkipDay(player)
end)
