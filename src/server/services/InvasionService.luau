--!strict
-- Invasão de vilão.
--
-- Ciclo: espera Config.InvasionInterval -> aviso (Config.InvasionWarning) -> chefão aparece
-- -> os jogadores atacam -> chefão derrotado ou foge depois de Config.InvasionDuration.
-- No Studio o intervalo e o aviso são curtos (Config.*Studio), para testar.
--
-- O chefão é uma Part chamada "Chefao" criada no Workspace, em cima da peça
-- Workspace > Arena (se existir; senão perto do centro do mapa). Ela tem os atributos
-- "Health" e "MaxHealth", que o cliente pode ler para a barra de vida.
--
-- Remotes (contrato em docs/PLANO-DA-DUPLA.md):
--   AttackBoss    cliente -> servidor, sem dados
--   InvasionState servidor -> clientes:
--     { state = "warning", startsAt }
--     { state = "started", health, maxHealth, endsAt }
--     { state = "health",  health, maxHealth }                    (no máximo 4 por segundo)
--     { state = "ended",   defeated, reward? }   reward só para quem participou:
--        { energy, fragments, sombra: boolean, damage, top: boolean }
--
-- Durante a invasão, InvasionService.IsActive() = true (libera a fusão secreta Supernova).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local RateLimiter = require(script.Parent.Parent.util.RateLimiter)
local RetentionService = require(script.Parent.RetentionService)

local InvasionService = {}

local active = false
local boss: BasePart? = nil
local health = 0
local maxHealth = 0
local damageBy: { [Player]: number } = {}
local lastHealthPush = 0
local stateRemote: RemoteEvent
local limiter = RateLimiter.new(Config.MaxRequestsPerSecond)

-- true enquanto uma invasão está acontecendo (usado pelas fusões secretas).
function InvasionService.IsActive(): boolean
	return active
end

local function interval(): number
	return if RunService:IsStudio() then Config.InvasionIntervalStudio else Config.InvasionInterval
end

local function warningTime(): number
	return if RunService:IsStudio() then Config.InvasionWarningStudio else Config.InvasionWarning
end

local function spawnBoss(): BasePart
	local part = Instance.new("Part")
	part.Name = "Chefao"
	part.Anchored = true
	part.Size = Vector3.new(10, 14, 10)
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(150, 20, 40)

	local arena = Workspace:FindFirstChild("Arena")
	local base = if arena and arena:IsA("BasePart") then arena.Position + Vector3.new(0, arena.Size.Y / 2, 0) else Vector3.new(0, 0, -40)
	part.Position = base + Vector3.new(0, part.Size.Y / 2, 0)

	part:SetAttribute("Health", health)
	part:SetAttribute("MaxHealth", maxHealth)
	part.Parent = Workspace
	return part
end

-- Distância do jogador até a borda do chefão.
local function inRange(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local localPos = part.CFrame:PointToObjectSpace(root.Position)
	local half = part.Size / 2
	local closest = Vector3.new(
		math.clamp(localPos.X, -half.X, half.X),
		math.clamp(localPos.Y, -half.Y, half.Y),
		math.clamp(localPos.Z, -half.Z, half.Z)
	)
	return (localPos - closest).Magnitude <= Config.BossAttackRange
end

local function pushHealth(force: boolean)
	local now = os.clock()
	if not force and now - lastHealthPush < 0.25 then
		return
	end
	lastHealthPush = now
	if boss then
		boss:SetAttribute("Health", health)
	end
	stateRemote:FireAllClients({ state = "health", health = health, maxHealth = maxHealth })
end

local function onAttack(player: Player)
	if not active or boss == nil or health <= 0 then
		return
	end
	if not limiter:Allow(player) or not DataService.IsLoaded(player) then
		return
	end
	if not inRange(player, boss :: BasePart) then
		return
	end
	local damage = Config.BossDamagePerHit * EconomyService.GetMultiplier(player)
	damage = math.min(damage, health)
	health -= damage
	damageBy[player] = (damageBy[player] or 0) + damage
	RetentionService.AddProgress(player, "boss", 1)
	pushHealth(health <= 0)
end

local function giveRewards(defeated: boolean)
	-- Quem causou mais dano.
	local topPlayer: Player? = nil
	local topDamage = 0
	for player, damage in damageBy do
		if damage > topDamage then
			topPlayer, topDamage = player, damage
		end
	end

	local factor = if defeated then 1 else Config.InvasionEscapePenalty
	for player, damage in damageBy do
		if player.Parent ~= Players or damage <= 0 then
			continue
		end
		local isTop = player == topPlayer
		local playerData = DataService.Get(player)
		-- Game pass Caçador de Vilões: Energia e Fragmentos da invasão multiplicados.
		local hunter = if playerData and table.find(playerData.passes, "CacadorDeViloes")
			then Config.VillainHunterMultiplier
			else 1
		local energy =
			math.floor(math.max(damage * Config.InvasionEnergyPerDamage, Config.InvasionMinEnergy) * factor * hunter)
		-- Caminho do Vilão: Fragmentos em dobro.
		local villain = if playerData and playerData.side == "Vilao" then Config.VillainFragmentMultiplier else 1
		local fragments = math.floor((Config.InvasionFragments + (if isTop then 2 else 0)) * factor * hunter * villain)
		local sombra = defeated and (isTop or math.random() < Config.InvasionSombraChance)

		EconomyService.AddEnergy(player, energy)
		DataService.Update(player, function(data)
			data.fragments += fragments
			if sombra then
				data.powers.Sombra = (data.powers.Sombra or 0) + 1
			end
		end)
		stateRemote:FireClient(player, {
			state = "ended",
			defeated = defeated,
			reward = { energy = energy, fragments = fragments, sombra = sombra, damage = damage, top = isTop },
		})
	end

	-- Quem não participou só fica sabendo que acabou.
	for _, player in Players:GetPlayers() do
		if damageBy[player] == nil then
			stateRemote:FireClient(player, { state = "ended", defeated = defeated })
		end
	end
end

local function runInvasion()
	-- Aviso
	stateRemote:FireAllClients({ state = "warning", startsAt = os.time() + warningTime() })
	print(`[InvasionService] Chefão chega em {warningTime()} s`)
	task.wait(warningTime())

	local playerCount = math.max(#Players:GetPlayers(), 1)
	maxHealth = Config.BossBaseHealth + Config.BossHealthPerPlayer * (playerCount - 1)
	health = maxHealth
	damageBy = {}
	active = true
	boss = spawnBoss()
	local endsAt = os.time() + Config.InvasionDuration
	stateRemote:FireAllClients({ state = "started", health = health, maxHealth = maxHealth, endsAt = endsAt })
	print(`[InvasionService] Chefão apareceu com {maxHealth} de vida`)

	while health > 0 and os.time() < endsAt do
		task.wait(0.2)
	end

	local defeated = health <= 0
	active = false
	if boss then
		boss:Destroy()
		boss = nil
	end
	print(`[InvasionService] Invasão acabou: {if defeated then "chefão derrotado" else "chefão fugiu"}`)
	giveRewards(defeated)
	damageBy = {}
end

function InvasionService.Init()
	stateRemote = Remotes.Get(Remotes.Names.InvasionState)
end

function InvasionService.Start()
	Remotes.Get(Remotes.Names.AttackBoss).OnServerEvent:Connect(onAttack)
	Players.PlayerRemoving:Connect(function(player)
		-- Quem sai no meio perde a parte dele.
		damageBy[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(interval())
			local ok, err = pcall(runInvasion)
			if not ok then
				warn(`[InvasionService] Erro na invasão: {err}`)
				active = false
				if boss then
					boss:Destroy()
					boss = nil
				end
			end
		end
	end)
end

return InvasionService
