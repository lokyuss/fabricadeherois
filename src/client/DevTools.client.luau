--!strict
-- Atalhos de teste, só funcionam no Roblox Studio (nunca no jogo publicado).
--   T = treinar             B = comprar Fogo        V = comprar Gelo
--   F = fundir Fogo+Gelo    G = fundir Fogo+Fogo (combinação que não existe)
--   E = equipar Vapor       U = desequipar Vapor
--   K = ganhar 10.000 de Energia (DevTools do servidor)   R = rebirth
--   Z = abrir a próxima zona   N = comprar Terra (poder da zona 2)
--   X = atacar o chefão (durante a invasão)
--   Robux/Gemas (DevTools do servidor):
--   1 a 6 = liga/desliga passe: 1 Energia 2x, 2 Auto-treino, 3 Espaço extra, 4 VIP,
--           5 Fusão Segura, 6 Caçador de Vilões
--   H = Dica com Gemas   J = Boost com Gemas
--   C = escolher o lado Herói   L = escolher o lado Vilão (precisa de 1 rebirth; trocar custa Gemas)
--   Q = resgatar a diária   7/8/9 = resgatar a missão 1/2/3   0 = fingir 1 h offline e um dia a mais
--   M = simular compra de Gemas (pacote P)   Y = simular Dica com Robux   P = simular Pacote de Energia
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
local unlockZone = Remotes.Get(Remotes.Names.UnlockZone)
local attackBoss = Remotes.Get(Remotes.Names.AttackBoss)

Remotes.Get(Remotes.Names.Leaderboards).OnClientEvent:Connect(function(boards)
	local mural = {}
	for _, item in boards.mural do
		table.insert(mural, `{item.name}: {item.heroName}`)
	end
	local function top(list)
		local out = {}
		for i, item in list do
			table.insert(out, `{i}. {item.name} ({item.value})`)
		end
		return table.concat(out, ", ")
	end
	print(`[DevTools] Mural: {table.concat(mural, " | ")} || Descobertas: {top(boards.discoverers)} || Energia: {top(boards.energy)}`)
end)

local lastHealthPrint = 0
Remotes.Get(Remotes.Names.InvasionState).OnClientEvent:Connect(function(info)
	if info.state == "health" then
		if os.clock() - lastHealthPrint < 1 and info.health > 0 then
			return
		end
		lastHealthPrint = os.clock()
		print(`[DevTools] Chefão: {math.floor(info.health)}/{info.maxHealth}`)
	elseif info.state == "ended" then
		local r = info.reward
		if r then
			print(`[DevTools] Invasão acabou (derrotado: {info.defeated}) | dano {math.floor(r.damage)} | +{r.energy} Energia | +{r.fragments} Fragmentos | Sombra: {r.sombra} | maior dano: {r.top}`)
		else
			print(`[DevTools] Invasão acabou (derrotado: {info.defeated}), sem participação`)
		end
	else
		print(`[DevTools] Invasão: {info.state}`)
	end
end)
local lastMaxZone = 1
local giveEnergy = ReplicatedStorage:WaitForChild("DevGiveEnergy", 10) :: RemoteEvent?
local togglePass = ReplicatedStorage:WaitForChild("DevTogglePass", 10) :: RemoteEvent?
local grantProduct = ReplicatedStorage:WaitForChild("DevGrantProduct", 10) :: RemoteEvent?
local useGems = Remotes.Get(Remotes.Names.UseGems)
local chooseSide = Remotes.Get(Remotes.Names.ChooseSide)
local claimDaily = Remotes.Get(Remotes.Names.ClaimDaily)
local claimQuest = Remotes.Get(Remotes.Names.ClaimQuest)
local skipDay = ReplicatedStorage:WaitForChild("DevSkipDay", 10) :: RemoteEvent?
local QUEST_KEYS = { [Enum.KeyCode.Seven] = 1, [Enum.KeyCode.Eight] = 2, [Enum.KeyCode.Nine] = 3 }

Remotes.Get(Remotes.Names.Rewards).OnClientEvent:Connect(function(reward)
	local parts = {}
	for key, value in reward do
		table.insert(parts, `{key}={value}`)
	end
	print(`[DevTools] Recompensa: {table.concat(parts, " ")}`)
end)

local PASS_KEYS = {
	[Enum.KeyCode.One] = "EnergiaX2",
	[Enum.KeyCode.Two] = "AutoTreino",
	[Enum.KeyCode.Three] = "EspacoExtra",
	[Enum.KeyCode.Four] = "VIP",
	[Enum.KeyCode.Five] = "FusaoSegura",
	[Enum.KeyCode.Six] = "CacadorDeViloes",
}
local PRODUCT_KEYS = {
	[Enum.KeyCode.M] = "GemasP",
	[Enum.KeyCode.Y] = "Dica",
	[Enum.KeyCode.P] = "Energia",
}

Remotes.Get(Remotes.Names.ShopResult).OnClientEvent:Connect(function(result)
	print(
		`[DevTools] Loja: {result.item} | ok: {result.ok} | motivo: {result.reason or "-"}`
			.. ` | herói: {result.heroName or "-"} | quantidade: {result.amount or "-"}`
	)
end)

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
	lastMaxZone = data.maxZone or lastMaxZone
	local powers = {}
	for id, count in data.powers do
		table.insert(powers, `{id} x{count}`)
	end
	local heroes = {}
	for id, count in data.heroes do
		local info = data.heroInfo and data.heroInfo[id]
		local label = if info then `{info.name} ({info.rarity})` else id
		table.insert(heroes, `{label} x{count}`)
	end
	print(
		`[DevTools] Energia: {data.energy} | Gemas: {data.gems} | Poderes: {table.concat(powers, ", ")}`
			.. ` | Heróis: {table.concat(heroes, ", ")} | Equipados: {table.concat(data.equipped, ", ")}`
			.. ` | Rebirths: {data.rebirths} | Zona máx: {data.maxZone}`
	)
	local hints = {}
	for heroId, hint in data.hints or {} do
		local cond = if hint.condition then ` ({hint.condition})` else ""
		table.insert(hints, `{heroId} = {table.concat(hint.ingredients, " + ")}{cond}`)
	end
	local boostLeft = math.max(0, (data.boostEndsAt or 0) - os.time())
	print(
		`[DevTools] Lado: {data.side or "-"} | Passes: {table.concat(data.passes or {}, ", ")} | Boost: {boostLeft}s`
			.. ` | Dicas: {table.concat(hints, "; ")}`
	)
	if data.daily and data.quests then
		local quests = {}
		for i, q in data.quests do
			table.insert(quests, `{i}. {q.text} {q.progress}/{q.goal}{if q.claimed then " (resgatada)" else ""}`)
		end
		print(
			`[DevTools] Diária: sequência {data.daily.streak}, resgatou hoje: {data.daily.claimedToday}, próxima: dia {data.daily.nextDay}`
				.. ` | Missões: {table.concat(quests, "; ")}`
		)
	end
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
	elseif key == Enum.KeyCode.Z then
		unlockZone:FireServer(lastMaxZone + 1)
	elseif key == Enum.KeyCode.N then
		buyPower:FireServer("Terra")
	elseif key == Enum.KeyCode.X then
		attackBoss:FireServer()
	elseif PASS_KEYS[key] and togglePass then
		togglePass:FireServer(PASS_KEYS[key])
	elseif PRODUCT_KEYS[key] and grantProduct then
		grantProduct:FireServer(PRODUCT_KEYS[key])
	elseif key == Enum.KeyCode.H then
		useGems:FireServer("Dica")
	elseif key == Enum.KeyCode.J then
		useGems:FireServer("Boost")
	elseif key == Enum.KeyCode.Q then
		claimDaily:FireServer()
	elseif QUEST_KEYS[key] then
		claimQuest:FireServer(QUEST_KEYS[key])
	elseif key == Enum.KeyCode.Zero and skipDay then
		skipDay:FireServer()
	elseif key == Enum.KeyCode.C then
		chooseSide:FireServer("Heroi")
	elseif key == Enum.KeyCode.L then
		chooseSide:FireServer("Vilao")
	end
end)

print("[DevTools] Atalhos: T treinar | B Fogo | V Gelo | F fundir | G fusão inválida | E/U equipar Vapor | K +10.000 | R rebirth | Z abrir zona | N Terra | X atacar chefão | 1-6 passes | H dica (Gemas) | J boost (Gemas) | C/L lado Herói/Vilão | Q diária | 7/8/9 missões | 0 pular dia | M Gemas | Y dica (Robux) | P Energia")
