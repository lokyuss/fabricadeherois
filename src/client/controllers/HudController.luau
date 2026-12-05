--!strict
-- HUD: contador de Energia e Gemas no canto da tela. Fase 1.
-- Atualiza pelo PlayerState.Changed e dá um "pulo" quando o valor sobe.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Format = require(script.Parent.Parent.Format)
local PlayerState = require(script.Parent.Parent.PlayerState)

type Counter = {
	label: TextLabel,
	scale: UIScale,
	title: string,
	color: Color3,
}

-- Posição da HUD: no canto esquerdo, abaixo da barra do topo e da janela do chat.
local EDGE_MARGIN = 12
local CHAT_FALLBACK_HEIGHT = 250 -- altura aproximada do chat no PC, quando não dá para medir
local MAX_TOP_FRACTION = 0.45 -- em telas pequenas, nunca desce além desta fração da altura

local HudController = {}

local gui: ScreenGui
local holder: Frame
local energyCounter: Counter
local gemsCounter: Counter

local function createCounter(parent: Instance, order: number, title: string, color: Color3): Counter
	local frame = Instance.new("Frame")
	frame.Name = title
	frame.Size = UDim2.fromOffset(220, 44)
	frame.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	frame.BackgroundTransparency = 0.2
	frame.LayoutOrder = order
	frame.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -20, 1, 0)
	label.Position = UDim2.fromOffset(12, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 22
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = color
	label.Text = `{title}: 0`
	label.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = label

	return { label = label, scale = scale, title = title, color = color }
end

local function pop(counter: Counter)
	counter.scale.Scale = 1.15
	counter.label.TextColor3 = Color3.new(1, 1, 1)
	local info = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(counter.scale, info, { Scale = 1 }):Play()
	TweenService:Create(counter.label, info, { TextColor3 = counter.color }):Play()
end

local function setValue(counter: Counter, value: number, oldValue: number?)
	counter.label.Text = `{counter.title}: {Format.Number(value)}`
	if oldValue ~= nil and value > oldValue then
		pop(counter)
	end
end

local function render(data: PlayerState.PlayerData, old: PlayerState.PlayerData?)
	setValue(energyCounter, data.energy, if old then old.energy else nil)
	setValue(gemsCounter, data.gems, if old then old.gems else nil)
end

local function getChatWindow(): Instance?
	if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		return nil
	end
	return TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
end

-- Onde termina a janela do chat, contando a partir de baixo da barra do topo.
local function getChatBottom(): number
	local chatWindow = getChatWindow()
	if chatWindow ~= nil then
		local ok, bottom = pcall(function()
			local config = chatWindow :: any
			if not config.Enabled then
				return 0
			end
			return config.AbsolutePosition.Y + config.AbsoluteSize.Y
		end)
		if ok and type(bottom) == "number" and bottom > 0 then
			return bottom
		end
	end
	-- Celular: o chat começa fechado, num botão da barra do topo.
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return 0
	end
	return CHAT_FALLBACK_HEIGHT
end

local function updatePosition()
	local topInset = GuiService:GetGuiInset().Y -- altura da barra do topo (maior no celular)
	local minTop = topInset + EDGE_MARGIN
	local wantedTop = topInset + getChatBottom() + EDGE_MARGIN
	local maxTop = math.max(minTop, gui.AbsoluteSize.Y * MAX_TOP_FRACTION)
	holder.Position = UDim2.fromOffset(EDGE_MARGIN, math.clamp(wantedTop, minTop, maxTop))
end

function HudController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- a posição já desconta a barra do topo (GetGuiInset)
	gui.Parent = playerGui

	holder = Instance.new("Frame")
	holder.Name = "Counters"
	holder.Size = UDim2.fromOffset(220, 100)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder

	energyCounter = createCounter(holder, 1, "⚡ Energia", Color3.fromRGB(255, 220, 70))
	gemsCounter = createCounter(holder, 2, "💎 Gemas", Color3.fromRGB(120, 220, 255))
end

function HudController.Start()
	updatePosition()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePosition) -- girou a tela ou mudou o tamanho
	local chatWindow = getChatWindow()
	if chatWindow ~= nil then
		pcall(function()
			chatWindow:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePosition)
			chatWindow:GetPropertyChangedSignal("AbsolutePosition"):Connect(updatePosition)
		end)
	end
	task.delay(3, updatePosition) -- o chat termina de montar um pouco depois do jogo abrir

	local data = PlayerState.Get()
	if data then
		render(data, nil)
	end
	PlayerState.Changed:Connect(render)
end

return HudController
