--!strict
-- Atalhos de teste, só funcionam no Roblox Studio (nunca no jogo publicado).
--   T = treinar (Remote Train)
--   B = comprar Fogo (Remote BuyPower)
-- Mostra na janela Saída cada DataChanged que chega do servidor.
-- Pode apagar quando a HUD e a loja estiverem prontas.

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local train = Remotes.Get(Remotes.Names.Train)
local buyPower = Remotes.Get(Remotes.Names.BuyPower)

Remotes.Get(Remotes.Names.DataChanged).OnClientEvent:Connect(function(data)
	local powers = {}
	for id, count in data.powers do
		table.insert(powers, `{id} x{count}`)
	end
	print(`[DevTools] Energia: {data.energy} | Gemas: {data.gems} | Poderes: {table.concat(powers, ", ")}`)
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if typing then
		return
	end
	if input.KeyCode == Enum.KeyCode.T then
		train:FireServer()
	elseif input.KeyCode == Enum.KeyCode.B then
		buyPower:FireServer("Fogo")
	end
end)

print("[DevTools] Atalhos de teste: T = treinar, B = comprar Fogo")
