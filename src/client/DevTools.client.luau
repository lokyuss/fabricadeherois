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
local fuse = Remotes.Get(Remotes.Names.Fuse)

Remotes.Get(Remotes.Names.Discovery).OnClientEvent:Connect(function(info)
	print(`[DevTools] ANÚNCIO ({info.kind}): {info.playerName} criou {info.heroName} ({info.rarity})`)
end)

Remotes.Get(Remotes.Names.FuseResult).OnClientEvent:Connect(function(result)
	if result.success then
		print(`[DevTools] Fusão: {result.heroName} ({result.rarity}) | nova: {result.isNew} | taxa: {result.fee}`)
	else
		local refunded = if result.refunded then table.concat(result.refunded, ", ") else ""
		print(`[DevTools] Fusão falhou: {result.reason} | taxa: {result.fee} | devolvido: {refunded}`)
	end
end)

Remotes.Get(Remotes.Names.DataChanged).OnClientEvent:Connect(function(data)
	local powers = {}
	for id, count in data.powers do
		table.insert(powers, `{id} x{count}`)
	end
	local heroes = {}
	for id, count in data.heroes do
		table.insert(heroes, `{id} x{count}`)
	end
	print(`[DevTools] Energia: {data.energy} | Poderes: {table.concat(powers, ", ")} | Heróis: {table.concat(heroes, ", ")}`)
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if typing then
		return
	end
	if input.KeyCode == Enum.KeyCode.T then
		train:FireServer()
	elseif input.KeyCode == Enum.KeyCode.B then
		buyPower:FireServer("Fogo")
	elseif input.KeyCode == Enum.KeyCode.V then
		buyPower:FireServer("Gelo")
	elseif input.KeyCode == Enum.KeyCode.F then
		fuse:FireServer({ "Fogo", "Gelo" })
	elseif input.KeyCode == Enum.KeyCode.G then
		fuse:FireServer({ "Fogo", "Fogo" }) -- combinação que não existe
	end
end)

print("[DevTools] Atalhos de teste: T = treinar, B = comprar Fogo, V = comprar Gelo, F = fundir Fogo+Gelo, G = fundir Fogo+Fogo")
