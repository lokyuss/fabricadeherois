--!strict
-- Efeitos de ambiente do laboratório da Zona1. Só cliente, só visual: nada aqui muda
-- Energia, poderes ou fusões, e nada é criado no servidor.
--
--   Reator (Zona1 > TrainPoint): pulsa devagar, faíscas ciano em espiral, anel de energia
--     girando; ao treinar, pulso forte, explosão de faíscas e o anel acelera.
--   Máquina (Zona1 > Decor > MaquinaCupula / MaquinaAnel): partículas roxas girando, anel
--     girando devagar; ao fundir, a cúpula pisca, flash branco, explosão na cor da raridade e som.
--   Loja (Zona1 > ShopPoint): brilho dourado subindo do chão.
--   Faixas (Zona1 > Decor > Faixa): luz correndo em direção à loja e à máquina.
--
-- Com StreamingEnabled as peças podem sair e voltar: cada efeito é recriado quando a peça volta.
-- A quantidade de partículas cai quando o nível gráfico do jogador está baixo.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local PlayerState = require(script.Parent.Parent.PlayerState)
local ServerApi = require(script.Parent.Parent.ServerApi)

-- Cores da identidade visual
local ENERGY = Color3.fromHex("#3DD6FF")
local GOLD = Color3.fromHex("#FFC83D")
local FUSION = Color3.fromHex("#B05CFF")
local WHITE = Color3.new(1, 1, 1)
local FAILED_FUSION = Color3.fromHex("#B8C1E8") -- combinação que não deu em nada

-- Cores das raridades, se o Rarity.luau ainda não estiver neste branch (mesmos valores aprovados).
local RARITY_FALLBACK: { [string]: Color3 } = {
	Comum = Color3.fromHex("#9AA6C8"),
	Raro = Color3.fromHex("#3D8BFF"),
	Epico = Color3.fromHex("#B05CFF"),
	Lendario = Color3.fromHex("#FFC83D"),
	Mitico = Color3.fromHex("#FF3D6E"),
}

-- Som provisório que já vem no Roblox. Para trocar, coloque aqui o id do som novo (rbxassetid://...).
local FUSION_SOUND_ID = "rbxasset://sounds/electronicpingshort.wav"

-- Geral
local MAP_WAIT_SECONDS = 10 -- quanto esperar cada peça antes de avisar (o efeito liga quando ela chegar)
local QUALITY_LOW = 0.35 -- multiplicador de partículas no gráfico baixo (níveis 1 a 3)
local QUALITY_MEDIUM = 0.7 -- gráfico médio (4 a 6) ou automático
-- Orçamento em repouso (gráfico alto): 6 x 1,4 + 8 x 1,2 + 5 x 2,2 = ~29 partículas vivas.

-- Reator (TrainPoint)
local PULSE_SECONDS = 1.5 -- meio ciclo do pulso (sobe em 1,5 s, desce em 1,5 s)
local PULSE_SIZE = 0.05 -- o reator cresce até 5%
local PULSE_LIGHT_MIN = 2
local PULSE_LIGHT_MAX = 5
local TRAIN_KICK = 0.12 -- pulso forte ao treinar (fração do tamanho)
local TRAIN_KICK_LIGHT = 8 -- brilho extra no pulso forte
local KICK_DECAY = 5 -- quão rápido o pulso forte some (por segundo)
local TRAIN_BURST = 15 -- faíscas na explosão do treino
local SPIRAL_RATE = 6 -- faíscas por segundo em repouso
local SPIRAL_LIFETIME = 1.4
local SPIRAL_RADIUS = 5
local SPIRAL_TURN_SPEED = 2.5 -- radianos por segundo
local RING_RADIUS = 6.5
local RING_SEGMENTS = 16
local RING_SPEED = 0.8 -- radianos por segundo
local RING_BOOST_SPEED = 6 -- velocidade do anel logo depois de treinar
local RING_BOOST_SECONDS = 0.5

-- Máquina de fusão
local MACHINE_SWIRL_RATE = 8
local MACHINE_SWIRL_LIFETIME = 1.2
local MACHINE_SWIRL_RADIUS = 3.5
local MACHINE_SWIRL_SPEED = 1.5 -- radianos por segundo
local MACHINE_RING_SPEED = 0.4 -- radianos por segundo
local MACHINE_BEADS = 4 -- contas de luz na borda do anel (mostram que ele gira)
local FUSION_BURST = 40
local FAILED_FUSION_BURST = 10
local FLASH_SECONDS = 0.35
local FLASH_LIGHT = 14

-- Loja
local SHOP_RATE = 5
local SHOP_LIFETIME = 2.2

-- Faixas do chão
local STRIPE_SPEED = 18 -- studs por segundo
local STRIPE_PULSE_LENGTH = 4
local STRIPE_TRAIL = 2 -- pedaços mais fracos atrás da luz
local STRIPE_PAUSE = 20 -- studs de "pausa" entre uma passada e outra
local SHOP_STRIPE_X = 16 -- faixa mais perto da loja vira dourada
local MACHINE_STRIPE_X = 0 -- faixa que leva à máquina vira roxa

type Reactor = {
	part: BasePart,
	baseSize: Vector3,
	light: PointLight?,
	ringHolder: BasePart,
	spiralHolder: BasePart,
	spiralAttachment: Attachment,
}

type Machine = {
	cupula: BasePart,
	cupulaColor: Color3,
	cupulaTransparency: number,
	light: PointLight?,
	lightColor: Color3,
	lightBrightness: number,
	holder: BasePart,
	swirlAttachment: Attachment,
	burst: ParticleEmitter,
	sound: Sound,
}

type Stripe = {
	part: BasePart,
	pulses: { BasePart },
	phase: number,
}

local AmbientFx = {}

local fxFolder: Folder
local userGameSettings = UserSettings():GetService("UserGameSettings")
local emitters: { { emitter: ParticleEmitter, baseRate: number } } = {}

local reactor: Reactor? = nil
local reactorBurst: ParticleEmitter? = nil
local pulse = Instance.new("NumberValue") -- vai de 0 a 1 e volta, pela TweenService
local kick = 0
local ringAngle = 0
local spiralAngle = 0
local ringBoostUntil = 0

local machine: Machine? = nil
local machineRing: BasePart? = nil
local machineRingBase: CFrame? = nil
local beads: { BasePart } = {}
local machineAngle = 0
local swirlAngle = 0

local stripes: { Stripe } = {}

-- Nível gráfico do jogador -> multiplicador de partículas.
local function qualityFactor(): number
	local level = userGameSettings.SavedQualityLevel
	if level == Enum.SavedQualitySetting.Automatic then
		return QUALITY_MEDIUM
	end
	local value = level.Value
	if value <= 3 then
		return QUALITY_LOW
	elseif value <= 6 then
		return QUALITY_MEDIUM
	end
	return 1
end

local function applyQuality()
	local factor = qualityFactor()
	for _, entry in emitters do
		entry.emitter.Rate = entry.baseRate * factor
	end
end

local function registerEmitter(emitter: ParticleEmitter, baseRate: number)
	table.insert(emitters, { emitter = emitter, baseRate = baseRate })
	emitter.Rate = baseRate * qualityFactor()
end

local function emitScaled(emitter: ParticleEmitter, amount: number)
	emitter:Emit(math.max(1, math.floor(amount * qualityFactor() + 0.5)))
end

-- Peça invisível só deste cliente, para segurar attachments e efeitos.
local function makeHolder(name: string, cframe: CFrame): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = cframe
	part.Parent = fxFolder
	return part
end

local function makeNeon(name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	if shape then
		part.Shape = shape
	end
	part.Parent = fxFolder
	return part
end

local function newEmitter(parent: Instance, color: Color3): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Parent = parent
	return emitter
end

-- Quando a peça com esse nome existe ou chega (StreamingEnabled), chama setup.
local function watch(parent: Instance, name: string, setup: (Instance) -> ())
	parent.ChildAdded:Connect(function(child)
		if child.Name == name then
			setup(child)
		end
	end)
	task.spawn(function()
		local found = parent:WaitForChild(name, MAP_WAIT_SECONDS)
		if found == nil then
			warn(`[AmbientFx] {parent:GetFullName()} > {name} não encontrado (ainda). O efeito liga quando a peça aparecer.`)
			return
		end
		for _, child in parent:GetChildren() do
			if child.Name == name then
				setup(child)
			end
		end
	end)
end

---------------------------------------------------------------- Reator

local function setupReactor(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local part = instance :: BasePart
	if reactor and reactor.part == part then
		return
	end
	if reactor then
		reactor.ringHolder:Destroy()
		reactor.spiralHolder:Destroy()
	end

	-- Anel de energia: polígono de Beams num suporte que gira. Alguns pedaços mais fortes
	-- que outros, senão o giro de um anel uniforme não aparece.
	local ringHolder = makeHolder("ReactorRing", part.CFrame * CFrame.Angles(math.rad(12), 0, 0))
	local points: { Attachment } = {}
	for index = 1, RING_SEGMENTS do
		local angle = (index - 1) / RING_SEGMENTS * math.pi * 2
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(math.cos(angle) * RING_RADIUS, 0, math.sin(angle) * RING_RADIUS)
		attachment.Parent = ringHolder
		points[index] = attachment
	end
	for index = 1, RING_SEGMENTS do
		local beam = Instance.new("Beam")
		beam.Attachment0 = points[index]
		beam.Attachment1 = points[index % RING_SEGMENTS + 1]
		beam.Color = ColorSequence.new(ENERGY)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0 = 0.35
		beam.Width1 = 0.35
		beam.Transparency = NumberSequence.new(if index % 4 == 0 then 0 else 0.65)
		beam.Parent = ringHolder
	end

	-- Faíscas em espiral: o ponto que emite gira em volta do reator e as faíscas sobem.
	local spiralHolder = makeHolder("ReactorSparks", CFrame.new(part.Position))
	local spiralAttachment = Instance.new("Attachment")
	spiralAttachment.Parent = spiralHolder

	local spiral = newEmitter(spiralAttachment, ENERGY)
	spiral.EmissionDirection = Enum.NormalId.Top
	spiral.Lifetime = NumberRange.new(SPIRAL_LIFETIME * 0.7, SPIRAL_LIFETIME)
	spiral.Speed = NumberRange.new(3, 5)
	spiral.SpreadAngle = Vector2.new(8, 8)
	spiral.Size = NumberSequence.new(0.3, 0)
	registerEmitter(spiral, SPIRAL_RATE)

	local centerAttachment = Instance.new("Attachment")
	centerAttachment.Parent = spiralHolder
	local burst = newEmitter(centerAttachment, ENERGY)
	burst.Enabled = false
	burst.Lifetime = NumberRange.new(0.4, 0.8)
	burst.Speed = NumberRange.new(10, 16)
	burst.Drag = 3
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Size = NumberSequence.new(0.45, 0)
	reactorBurst = burst

	reactor = {
		part = part,
		baseSize = part.Size,
		light = part:FindFirstChildOfClass("PointLight"),
		ringHolder = ringHolder,
		spiralHolder = spiralHolder,
		spiralAttachment = spiralAttachment,
	}
end

local function onTrained()
	kick = TRAIN_KICK
	ringBoostUntil = os.clock() + RING_BOOST_SECONDS
	if reactorBurst and reactorBurst.Parent then
		emitScaled(reactorBurst, TRAIN_BURST)
	end
end

local function updateReactor(dt: number)
	local current = reactor
	if current == nil or current.part.Parent == nil then
		return
	end
	kick *= math.exp(-KICK_DECAY * dt)
	if kick < 0.001 then
		kick = 0
	end
	local grow = pulse.Value * PULSE_SIZE + kick
	current.part.Size = current.baseSize * (1 + grow)
	if current.light then
		local base = PULSE_LIGHT_MIN + (PULSE_LIGHT_MAX - PULSE_LIGHT_MIN) * pulse.Value
		current.light.Brightness = base + kick / TRAIN_KICK * TRAIN_KICK_LIGHT
	end

	local speed = if os.clock() < ringBoostUntil then RING_BOOST_SPEED else RING_SPEED
	ringAngle += speed * dt
	current.ringHolder.CFrame = CFrame.new(current.part.Position)
		* CFrame.Angles(math.rad(12), 0, 0)
		* CFrame.Angles(0, ringAngle, 0)

	spiralAngle += SPIRAL_TURN_SPEED * dt
	current.spiralHolder.CFrame = CFrame.new(current.part.Position)
	current.spiralAttachment.Position =
		Vector3.new(math.cos(spiralAngle) * SPIRAL_RADIUS, -current.baseSize.Y / 2, math.sin(spiralAngle) * SPIRAL_RADIUS)
end

---------------------------------------------------------------- Máquina de fusão

local function setupMachine(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local cupula = instance :: BasePart
	if machine and machine.cupula == cupula then
		return
	end
	if machine then
		machine.holder:Destroy()
	end

	local holder = makeHolder("MachineFx", CFrame.new(cupula.Position))

	local swirlAttachment = Instance.new("Attachment")
	swirlAttachment.Parent = holder
	local swirl = newEmitter(swirlAttachment, FUSION)
	swirl.Lifetime = NumberRange.new(MACHINE_SWIRL_LIFETIME * 0.7, MACHINE_SWIRL_LIFETIME)
	swirl.Speed = NumberRange.new(0.3, 1)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.Size = NumberSequence.new(0.5, 0)
	registerEmitter(swirl, MACHINE_SWIRL_RATE)

	local centerAttachment = Instance.new("Attachment")
	centerAttachment.Parent = holder
	local burst = newEmitter(centerAttachment, FUSION)
	burst.Enabled = false
	burst.Lifetime = NumberRange.new(0.5, 1)
	burst.Speed = NumberRange.new(14, 22)
	burst.Drag = 3
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Size = NumberSequence.new(0.7, 0)

	local sound = Instance.new("Sound")
	sound.Name = "FusionFx"
	sound.SoundId = FUSION_SOUND_ID
	sound.PlaybackSpeed = 0.7
	sound.Volume = 0.8
	sound.RollOffMaxDistance = 150
	sound.Parent = holder

	local light = cupula:FindFirstChildOfClass("PointLight")
	machine = {
		cupula = cupula,
		cupulaColor = cupula.Color,
		cupulaTransparency = cupula.Transparency,
		light = light,
		lightColor = if light then light.Color else FUSION,
		lightBrightness = if light then light.Brightness else 3,
		holder = holder,
		swirlAttachment = swirlAttachment,
		burst = burst,
		sound = sound,
	}
end

local function setupMachineRing(instance: Instance)
	if not instance:IsA("BasePart") or machineRing == instance then
		return
	end
	machineRing = instance :: BasePart
	machineRingBase = (instance :: BasePart).CFrame
	for _, bead in beads do
		bead:Destroy()
	end
	table.clear(beads)
	for index = 1, MACHINE_BEADS do
		beads[index] = makeNeon("MachineBead", Vector3.new(0.7, 0.7, 0.7), FUSION, Enum.PartType.Ball)
	end
end

local function updateMachine(dt: number)
	local current = machine
	if current and current.cupula.Parent then
		swirlAngle += MACHINE_SWIRL_SPEED * dt
		current.holder.CFrame = CFrame.new(current.cupula.Position)
		local height = math.sin(swirlAngle * 0.7) * 1.5
		current.swirlAttachment.Position =
			Vector3.new(math.cos(swirlAngle) * MACHINE_SWIRL_RADIUS, height, math.sin(swirlAngle) * MACHINE_SWIRL_RADIUS)
	end

	local ring = machineRing
	local base = machineRingBase
	if ring and base and ring.Parent then
		machineAngle += MACHINE_RING_SPEED * dt
		-- O anel é um cilindro deitado: o eixo dele é o X local.
		ring.CFrame = base * CFrame.Angles(machineAngle, 0, 0)
		local radius = ring.Size.Y / 2 - 0.4
		for index, bead in beads do
			local angle = machineAngle + (index - 1) / #beads * math.pi * 2
			bead.CFrame = base * CFrame.Angles(angle, 0, 0) * CFrame.new(0.3, radius, 0)
		end
	end
end

local rarityColors: { [string]: Color3 } = RARITY_FALLBACK
local rarityModule = script.Parent.Parent:FindFirstChild("Rarity")
if rarityModule and rarityModule:IsA("ModuleScript") then
	local loaded = (require :: any)(rarityModule)
	if type(loaded) == "table" and type(loaded.Colors) == "table" then
		rarityColors = loaded.Colors
	end
end

local function onFused(result: any)
	local current = machine
	if current == nil or current.cupula.Parent == nil then
		return
	end
	local success = result.success == true
	if not success and result.reason ~= "invalid" then
		return -- sem Energia ou sem os itens: nada foi fundido
	end
	local color = if success then (rarityColors[result.rarity] or FUSION) else FAILED_FUSION

	current.burst.Color = ColorSequence.new(color, WHITE)
	emitScaled(current.burst, if success then FUSION_BURST else FAILED_FUSION_BURST)
	current.sound.PlaybackSpeed = if success then 0.7 else 0.45
	current.sound:Play()
	if not success then
		return
	end

	-- A cúpula pisca em branco e volta.
	local back = TweenInfo.new(FLASH_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	current.cupula.Color = WHITE
	current.cupula.Transparency = math.min(current.cupulaTransparency, 0.2)
	TweenService:Create(current.cupula, back, {
		Color = current.cupulaColor,
		Transparency = current.cupulaTransparency,
	}):Play()
	if current.light then
		current.light.Color = WHITE
		current.light.Brightness = FLASH_LIGHT
		TweenService:Create(current.light, back, {
			Color = current.lightColor,
			Brightness = current.lightBrightness,
		}):Play()
	end

	-- Flash branco: uma bola de luz que cresce e some.
	local flash = makeNeon("FusionFlash", current.cupula.Size * 0.5, WHITE, Enum.PartType.Ball)
	flash.CFrame = CFrame.new(current.cupula.Position)
	flash.Transparency = 0.1
	local grow = TweenService:Create(flash, back, { Size = current.cupula.Size * 1.6, Transparency = 1 })
	grow.Completed:Connect(function()
		flash:Destroy()
	end)
	grow:Play()
end

---------------------------------------------------------------- Loja

local function setupShop(instance: Instance)
	if not instance:IsA("BasePart") or instance:FindFirstChild("AmbientGlow") then
		return
	end
	-- Emissor direto na peça: as partículas saem da face de cima e sobem.
	local glow = newEmitter(instance, GOLD)
	glow.Name = "AmbientGlow"
	glow.EmissionDirection = Enum.NormalId.Top
	glow.Lifetime = NumberRange.new(SHOP_LIFETIME * 0.6, SHOP_LIFETIME)
	glow.Speed = NumberRange.new(1.5, 3)
	glow.SpreadAngle = Vector2.new(10, 10)
	glow.Acceleration = Vector3.new(0, 1, 0)
	glow.Size = NumberSequence.new(0.35, 0)
	glow.Transparency = NumberSequence.new(0.2, 1)
	registerEmitter(glow, SHOP_RATE)
end

---------------------------------------------------------------- Faixas

local function stripeColor(part: BasePart): Color3
	local x = part.Position.X
	if math.abs(x - SHOP_STRIPE_X) < 5 then
		return GOLD
	elseif math.abs(x - MACHINE_STRIPE_X) < 3 then
		return FUSION
	end
	return ENERGY:Lerp(WHITE, 0.35)
end

local function setupStripe(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local part = instance :: BasePart
	for _, stripe in stripes do
		if stripe.part == part then
			return
		end
	end
	local color = stripeColor(part)
	local pulses = {}
	for index = 0, STRIPE_TRAIL do
		local piece = makeNeon(
			"StripeLight",
			Vector3.new(part.Size.X + 0.1, part.Size.Y + 0.06, STRIPE_PULSE_LENGTH),
			color
		)
		piece.Transparency = index / (STRIPE_TRAIL + 1)
		table.insert(pulses, piece)
	end
	table.insert(stripes, { part = part, pulses = pulses, phase = #stripes * 13 })
end

local function updateStripes()
	local now = os.clock()
	for index = #stripes, 1, -1 do
		local stripe = stripes[index]
		if stripe.part.Parent == nil then
			for _, piece in stripe.pulses do
				piece:Destroy()
			end
			table.remove(stripes, index)
		else
			-- Corre do lado do spawn (+Z) para o lado da loja e da máquina (-Z).
			local length = stripe.part.Size.Z
			local travel = (now * STRIPE_SPEED + stripe.phase) % (length + STRIPE_PAUSE)
			for pieceIndex, piece in stripe.pulses do
				local offset = travel - (pieceIndex - 1) * STRIPE_PULSE_LENGTH
				local z = length / 2 - offset
				local visible = offset >= 0 and z >= -length / 2
				piece.LocalTransparencyModifier = if visible then 0 else 1
				piece.CFrame = stripe.part.CFrame * CFrame.new(0, 0.03, z)
			end
		end
	end
end

----------------------------------------------------------------

function AmbientFx.Init()
	local folder = Instance.new("Folder")
	folder.Name = "AmbientFx (cliente)"
	folder.Parent = workspace
	fxFolder = folder

	TweenService:Create(
		pulse,
		TweenInfo.new(PULSE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Value = 1 }
	):Play()
end

function AmbientFx.Start()
	userGameSettings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(applyQuality)

	-- Treinou: a Energia do jogador subiu (o valor vem do servidor).
	PlayerState.Changed:Connect(function(new: PlayerState.PlayerData, old: PlayerState.PlayerData?)
		if old and new.energy > old.energy then
			onTrained()
		end
	end)

	local onFuseResult = (ServerApi :: any).OnFuseResult
	if type(onFuseResult) == "function" then
		onFuseResult(onFused)
	else
		warn("[AmbientFx] ServerApi.OnFuseResult ainda não existe neste branch: efeito da fusão desligado.")
	end

	RunService.Heartbeat:Connect(function(dt)
		updateReactor(dt)
		updateMachine(dt)
		updateStripes()
	end)

	local zone = workspace:WaitForChild("Zona1", MAP_WAIT_SECONDS)
	if zone == nil then
		warn("[AmbientFx] Workspace > Zona1 não encontrada. Sem efeitos de ambiente.")
		return
	end
	watch(zone, "TrainPoint", setupReactor)
	watch(zone, "ShopPoint", setupShop)

	local decor = zone:WaitForChild("Decor", MAP_WAIT_SECONDS)
	if decor == nil then
		warn("[AmbientFx] Workspace > Zona1 > Decor não encontrada. Sem efeitos da máquina e das faixas.")
		return
	end
	watch(decor, "MaquinaCupula", setupMachine)
	watch(decor, "MaquinaAnel", setupMachineRing)
	watch(decor, "Faixa", setupStripe)
end

return AmbientFx
