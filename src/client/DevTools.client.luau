--!strict
-- Atalhos de teste, só funcionam no Roblox Studio (nunca no jogo publicado).
--   T = treinar             B = comprar Fogo        V = comprar Gelo
--   F = fundir Fogo+Gelo    G = fundir Fogo+Fogo (combinação que não existe)
--   E = equipar Vapor       U = desequipar Vapor
--   K = ganhar 10.000 de Energia (DevTools do servidor)   R = rebirth
-- Mostra na janela Saída cada DataChanged, resultado de fusão e anúncio.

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
local equipHero = Remotes.Get(Remotes.Names.EquipHero)
local rebirth = Remotes.Get(Remotes.Names.Rebirth)
local giveEnergy = ReplicatedStorage:WaitForChild("DevGiveEnergy", 10) :: RemoteEvent?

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
	print(
		`[DevTools] Energia: {data.energy} | Gemas: {data.gems} | Poderes: {table.concat(powers, ", ")}`
			.. ` | Heróis: {table.concat(heroes, ", ")} | Equipados: {table.concat(data.equipped, ", ")}`
			.. ` | Rebirths: {data.rebirths}`
	)
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if typing then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.T then
		train:FireServer()
	elseif key == Enum.KeyCode.B then
		buyPower:FireServer("Fogo")
	elseif key == Enum.KeyCode.V then
		buyPower:FireServer("Gelo")
	elseif key == Enum.KeyCode.F then
		fuse:FireServer({ "Fogo", "Gelo" })
	elseif key == Enum.KeyCode.G then
		fuse:FireServer({ "Fogo", "Fogo" })
	elseif key == Enum.KeyCode.E then
		equipHero:FireServer("Vapor", true)
	elseif key == Enum.KeyCode.U then
		equipHero:FireServer("Vapor", false)
	elseif key == Enum.KeyCode.K and giveEnergy then
		giveEnergy:FireServer()
	elseif key == Enum.KeyCode.R then
		rebirth:FireServer()
	end
end)

print("[DevTools] Atalhos: T treinar | B Fogo | V Gelo | F fundir | G fusão inválida | E/U equipar Vapor | K +10.000 | R rebirth")
