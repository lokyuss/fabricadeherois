--!strict
-- Ponto de treino da zona 1 (Workspace > Zona1 > TrainPoint). Fase 1.
-- Clicar (ou tocar, no celular) pede um treino ao servidor. O "+N" que sobe mostra
-- quanto de Energia o servidor realmente deu (diferença que voltou), não um valor fixo.

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.data.Config)
local PlayerState = require(script.Parent.Parent.PlayerState)
local ServerApi = require(script.Parent.Parent.ServerApi)
local Format = require(script.Parent.Parent.Format)

-- Som provisório que já vem no Roblox. Para trocar, coloque aqui o id do som novo (rbxassetid://...).
local CLICK_SOUND_ID = "rbxasset://sounds/clickfast.wav"

local MAP_WAIT_SECONDS = 10 -- quanto esperar o mapa carregar antes de avisar
local POPUP_WINDOW = 1.5 -- segundos depois de um clique em que a Energia que subir vira "+N"

local TrainController = {}

local clickSound: Sound
local effectsGui: ScreenGui
local trainPoint: BasePart? = nil
local emitter: ParticleEmitter? = nil
local clickConnection: RBXScriptConnection? = nil
local lastClickAt = -math.huge

local function createEmitter(part: BasePart): ParticleEmitter
	local attachment = Instance.new("Attachment")
	attachment.Name = "TrainEffect"
	attachment.Position = Vector3.new(0, part.Size.Y / 2, 0)
	attachment.Parent = part

	local particles = Instance.new("ParticleEmitter")
	particles.Enabled = false
	particles.Color = ColorSequence.new(Color3.fromRGB(255, 230, 90))
	particles.LightEmission = 1
	particles.Lifetime = NumberRange.new(0.3, 0.6)
	particles.Speed = NumberRange.new(6, 10)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Size = NumberSequence.new(0.4, 0)
	particles.Parent = attachment
	return particles
end

local function showPopup(amount: number)
	local part = trainPoint
	if part == nil or part.Parent == nil then
		return
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Adornee = part
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(140, 50)
	billboard.StudsOffset = Vector3.new(math.random(-15, 15) / 10, part.Size.Y / 2 + 1.5, 0)
	billboard.Parent = effectsGui

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 32
	label.TextColor3 = Color3.fromRGB(255, 220, 70)
	label.Text = `+{Format.Number(amount)}`
	label.Parent = billboard

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = label

	local info = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, { StudsOffset = billboard.StudsOffset + Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1 }):Play()
	local fade = TweenService:Create(stroke, info, { Transparency = 1 })
	fade.Completed:Connect(function()
		billboard:Destroy()
	end)
	fade:Play()
end

local function onClick()
	lastClickAt = os.clock()
	clickSound:Play()
	if emitter then
		emitter:Emit(12)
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
	emitter = createEmitter(part)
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

	local folder = Instance.new("ScreenGui") -- guarda os "+N"; sobrevive ao renascer
	folder.ResetOnSpawn = false
	folder.Name = "TrainEffects"
	folder.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	effectsGui = folder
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
