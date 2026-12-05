--!strict
-- Heróis equipados, rebirth e abertura de zonas.
--
-- Remotes (contrato em docs/PLANO-DA-DUPLA.md):
--   EquipHero cliente -> servidor: heroId: string, equip: boolean
--   Rebirth   cliente -> servidor: sem dados
-- O resultado volta pelo DataChanged (equipped e rebirths mudam).
--
-- Regras:
-- - Equipar: precisa ter o herói, não pode estar equipado e precisa de espaço livre
--   (Config.HeroSlots(rebirths, tem o game pass EspacoExtra)). O bônus de ganho é calculado no EconomyService.
-- - Rebirth: precisa de Config.RebirthCost(rebirths) de Energia. Zera Energia e poderes,
--   mantém heróis, descobertas, títulos e zonas. Ganha ×Config.RebirthMultiplier
--   permanente e +1 espaço de herói.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.Parent.util.RateLimiter)

local ProgressionService = {}

local limiter = RateLimiter.new(5)

local function onEquipHero(player: Player, heroId: unknown, equip: unknown)
	if not limiter:Allow(player) then
		return
	end
	if typeof(heroId) ~= "string" or typeof(equip) ~= "boolean" then
		return
	end
	local data = DataService.Get(player)
	if data == nil then
		return
	end

	local index = table.find(data.equipped, heroId)
	if equip then
		local owned = data.heroes[heroId] or 0
		if owned <= 0 or index ~= nil then
			return
		end
		if #data.equipped >= Config.HeroSlots(data.rebirths, table.find(data.passes, "EspacoExtra") ~= nil) then
			return -- sem espaço
		end
		DataService.Update(player, function(d)
			table.insert(d.equipped, heroId)
		end)
	else
		if index == nil then
			return
		end
		DataService.Update(player, function(d)
			table.remove(d.equipped, index)
		end)
	end
end

local function onRebirth(player: Player)
	if not limiter:Allow(player) then
		return
	end
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	local cost = Config.RebirthCost(data.rebirths)
	if data.energy < cost then
		return
	end
	DataService.Update(player, function(d)
		d.energy = 0
		d.powers = {}
		d.rebirths += 1
	end)
	print(`[ProgressionService] {player.Name} fez o rebirth nº {data.rebirths}`)
end

-- Abre o portão da próxima zona. Só aceita a zona logo depois da maior já aberta.
local function onUnlockZone(player: Player, zone: unknown)
	if not limiter:Allow(player) then
		return
	end
	if typeof(zone) ~= "number" then
		return
	end
	local data = DataService.Get(player)
	if data == nil or zone ~= data.maxZone + 1 then
		return
	end
	local cost = (Config.ZoneUnlockCost :: { [number]: number })[zone]
	if cost == nil or data.energy < cost then
		return -- zona não existe ou Energia insuficiente
	end
	DataService.Update(player, function(d)
		d.energy -= cost
		d.maxZone = zone
	end)
	print(`[ProgressionService] {player.Name} abriu a zona {zone}`)
end

function ProgressionService.Init() end

function ProgressionService.Start()
	Remotes.Get(Remotes.Names.EquipHero).OnServerEvent:Connect(onEquipHero)
	Remotes.Get(Remotes.Names.Rebirth).OnServerEvent:Connect(onRebirth)
	Remotes.Get(Remotes.Names.UnlockZone).OnServerEvent:Connect(onUnlockZone)
end

return ProgressionService
