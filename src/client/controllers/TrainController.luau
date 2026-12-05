--!strict
-- Ponto de treino da zona 1 (Workspace > Zona1 > TrainPoint). Fase 1.
-- Clicar (ou tocar, no celular) pede um treino ao servidor. O "+N" que salta mostra
-- quanto de Energia o servidor realmente deu (diferença que voltou), não um valor fixo.
--
-- Efeitos "suculentos" (só visuais, não mudam o ganho): faísca e partículas no TrainPoint,
-- tremida leve da câmera, som que sobe de tom com o combo e "COMBO xN!" nos cliques seguidos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.data.Config)
local Format = require(script.Parent.Parent.Format)
local PlayerState = require(script.Parent.Parent.PlayerState)
local ServerApi = require(script.Parent.Parent.ServerApi)
local Theme = require(script.Parent.Parent.Theme)

-- Som provisório que já vem no Roblox. Para trocar, coloque aqui o id do som novo (rbxassetid://...).
local CLICK_SOUND_ID = "rbxasset://sounds/clickfast.wav"

local MAP_WAIT_SECONDS = 10 -- quanto esperar o mapa carregar antes de avisar
local POPUP_WINDOW = 1.5 -- segundos depois de um clique em que a Energia que subir vira "+N"

local COMBO_WINDOW = 0.6 -- segundos entre cliques para o combo continuar
local COMBO_STEP = 5 -- mostra o combo a cada 5 cliques (x5, x10, x15...)
local COMBO_MAX_TEXT = 96 -- tamanho máximo do texto do combo

local SHAKE_SECONDS = 0.12 -- tremida da câmera: bem curta
local SHAKE_STRENGTH = 0.08 -- studs: bem sutil
local SHAKE_BIND_NAME = "TrainCameraShake"

local TrainController = {}

local clickSound: Sound
local effectsGui: ScreenGui
local comboLabel: TextLabel
local trainPoint: BasePart? = nil
local burst: ParticleEmitter? = nil
local sparks: ParticleEmitter? = nil
local clickConnection: RBXScriptConnection? = nil
local lastClickAt = -math.huge
local combo = 0
local comboToken = 0 -- muda a cada "xN" mostrado
local shakeUntil = 0
local shaking = false

local function createEffects(part: BasePart)
	local attachment = Instance.new("Attachment")
	attachment.Name = "TrainEffect"
	attachment.Position = Vector3.new(0, part.Size.Y / 2, 0)
	attachment.Parent = part

	-- Bolinhas de Energia (ciano) espalhando.
	local orbs = Instance.new("ParticleEmitter")
	orbs.Enabled = false
	orbs.Color = ColorSequence.new(Theme.Colors.Energy, Theme.Colors.Text)
	orbs.LightEmission = 1
	orbs.Lifetime = NumberRange.new(0.35, 0.6)
	orbs.Speed = NumberRange.new(7, 12)
	orbs.Drag = 4
	orbs.SpreadAngle = Vector2.new(180, 180)
	orbs.Size = NumberSequence.new(0.5, 0)
	orbs.Parent = attachment
	burst = orbs

	-- Faíscas rápidas e finas (ouro), que caem um pouco.
	local spark = Instance.new("ParticleEmitter")
	spark.Enabled = false
	spark.Color = ColorSequence.new(Theme.Colors.Gold, Theme.Colors.Text)
	spark.LightEmission = 1
	spark.Lifetime = NumberRange.new(0.15, 0.3)
	spark.Speed = NumberRange.new(18, 28)
	spark.SpreadAngle = Vector2.new(70, 70)
	spark.EmissionDirection = Enum.NormalId.Top
	spark.Acceleration = Vector3.new(0, -40, 0)
	spark.Size = NumberSequence.new(0.18, 0)
	spark.Squash = NumberSequence.new(-2) -- esticadas, como risco de faísca
	spark.Parent = attachment
	sparks = spark
end

local function showPopup(amount: number)
	local part = trainPoint
	if part == nil or part.Parent == nil then
		return
	end

	local startOffset = Vector3.new(math.random(-15, 15) / 10, part.Size.Y / 2 + 1.5, 0)
	local billboard = Instance.new("BillboardGui")
	billboard.Adornee = part
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(200, 80)
	billboard.StudsOffset = startOffset
	billboard.Parent = effectsGui

	local label = Theme.Title(billboard, `+{Format.Number(amount)}`, 44, Theme.Colors.Energy)
	label.Size = UDim2.fromScale(1, 1)
	local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke

	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = label

	-- Salta (cresce passando do tamanho), sobe e some.
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local rise = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, rise, { StudsOffset = startOffset + Vector3.new(0, 3.5, 0) }):Play()
	local fadeInfo = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.55)
	TweenService:Create(label, fadeInfo, { TextTransparency = 1 }):Play()
	local fade = TweenService:Create(stroke, fadeInfo, { Transparency = 1 })
	fade.Completed:Connect(function()
		billboard:Destroy()
	end)
	fade:Play()
end

local function showCombo(count: number)
	comboLabel.Text = if count == COMBO_STEP then `COMBO x{count}!` else `x{count}!`
	comboLabel.TextSize = math.min(40 + count * 2, COMBO_MAX_TEXT)
	comboLabel.Rotation = math.random(-8, 8)
	comboLabel.TextTransparency = 0
	local stroke = comboLabel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 0
	end
	Theme.Pop(comboLabel, 0.5)

	-- Some depois de um tempo, a menos que outro "xN" tenha aparecido nesse meio-tempo.
	comboToken += 1
	local myToken = comboToken
	task.delay(0.8, function()
		if comboToken == myToken then
			local fadeInfo = TweenInfo.new(0.3)
			TweenService:Create(comboLabel, fadeInfo, { TextTransparency = 1 }):Play()
			if stroke then
				TweenService:Create(stroke, fadeInfo, { Transparency = 1 }):Play()
			end
		end
	end)
end

-- Tremida leve: desloca a câmera depois que o script da câmera a posiciona, por poucos quadros.
local function shakeCamera()
	shakeUntil = os.clock() + SHAKE_SECONDS
	if shaking then
		return
	end
	shaking = true
	RunService:BindToRenderStep(SHAKE_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		local remaining = shakeUntil - os.clock()
		if remaining <= 0 or camera == nil then
			RunService:UnbindFromRenderStep(SHAKE_BIND_NAME)
			shaking = false
			return
		end
		local strength = SHAKE_STRENGTH * (remaining / SHAKE_SECONDS)
		local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * 2 * strength
		camera.CFrame = camera.CFrame * CFrame.new(offset)
	end)
end

local function onClick()
	local now = os.clock()
	combo = if now - lastClickAt <= COMBO_WINDOW then combo + 1 else 1
	lastClickAt = now

	clickSound.PlaybackSpeed = 1 + math.min(combo, 20) * 0.02
	clickSound:Play()
	if burst then
		burst:Emit(14)
	end
	if sparks then
		sparks:Emit(8)
	end
	shakeCamera()
	if combo % COMBO_STEP == 0 then
		showCombo(combo)
	end

	ServerApi.Train()
end

local function bindTrainPoint(instance: Instance)
	if not instance:IsA("BasePart") then
		warn("[TrainController] Zona1 > TrainPoint precisa ser uma Part.")
		return
	end
	local part = instance :: BasePart

	-- Usa o ClickDetector do mapa; se não tiver, cria um só neste cliente.
	local detector: ClickDetector
	local existing = part:FindFirstChildOfClass("ClickDetector")
	if existing then
		detector = existing
	else
		detector = Instance.new("ClickDetector")
		detector.Parent = part
	end
	-- Mesma distância que o servidor aceita: de mais longe o clique não aparece,
	-- em vez de mostrar o efeito e não dar Energia.
	detector.MaxActivationDistance = Config.TrainRange

	if clickConnection then
		clickConnection:Disconnect()
	end
	trainPoint = part
	createEffects(part)
	clickConnection = detector.MouseClick:Connect(onClick)
end

local function onDataChanged(new: PlayerState.PlayerData, old: PlayerState.PlayerData?)
	if old == nil or new.energy <= old.energy then
		return
	end
	if os.clock() - lastClickAt <= POPUP_WINDOW then
		showPopup(new.energy - old.energy)
	end
end

function TrainController.Init()
	clickSound = Instance.new("Sound")
	clickSound.Name = "TrainClick"
	clickSound.SoundId = CLICK_SOUND_ID
	clickSound.Volume = 0.5
	clickSound.Parent = SoundService

	local gui = Instance.new("ScreenGui") -- guarda os "+N" e o combo; sobrevive ao renascer
	gui.Name = "TrainEffects"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	effectsGui = gui

	comboLabel = Theme.Title(gui, "", 48, Theme.Colors.Gold)
	comboLabel.Name = "Combo"
	comboLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	comboLabel.Position = UDim2.fromScale(0.5, 0.3)
	comboLabel.Size = UDim2.fromOffset(400, 110)
	comboLabel.TextTransparency = 1
	local stroke = comboLabel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 1
	end
end

function TrainController.Start()
	PlayerState.Changed:Connect(onDataChanged)

	local zone = workspace:WaitForChild("Zona1", MAP_WAIT_SECONDS)
	if zone == nil then
		warn("[TrainController] Workspace > Zona1 não encontrada. O treino fica desligado.")
		return
	end

	-- Com StreamingEnabled a peça pode sair e voltar: liga de novo quando ela reaparecer.
	zone.ChildAdded:Connect(function(child)
		if child.Name == "TrainPoint" then
			bindTrainPoint(child)
		end
	end)

	local point = zone:WaitForChild("TrainPoint", MAP_WAIT_SECONDS)
	if point == nil then
		warn("[TrainController] Workspace > Zona1 > TrainPoint não encontrado.")
		return
	end
	if trainPoint ~= point then
		bindTrainPoint(point)
	end
end

return TrainController
