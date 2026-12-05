--!strict
-- HUD: contador de Energia e Gemas no topo central da tela. Fase 1.
-- Atualiza pelo PlayerState.Changed e dá um "pulo" quando o valor sobe.
--
-- Fica no topo central porque o canto esquerdo é do chat e o direito é do botão
-- do jogador e da lista de jogadores. A barra do topo é descontada pelo próprio
-- ScreenGui (IgnoreGuiInset = false), que também acompanha a barra maior do celular.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Format = require(script.Parent.Parent.Format)
local PlayerState = require(script.Parent.Parent.PlayerState)

type Counter = {
	label: TextLabel,
	scale: UIScale,
	title: string,
	color: Color3,
}

local TOP_MARGIN = 8 -- espaço abaixo da barra do topo
local COUNTER_HEIGHT = 40
local COUNTER_GAP = 8

local HudController = {}

local energyCounter: Counter
local gemsCounter: Counter

local function createCounter(parent: Instance, order: number, title: string, color: Color3): Counter
	-- A largura acompanha o texto (AutomaticSize), para caber números grandes.
	local frame = Instance.new("Frame")
	frame.Name = title
	frame.Size = UDim2.fromOffset(0, COUNTER_HEIGHT)
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	frame.BackgroundTransparency = 0.2
	frame.LayoutOrder = order
	frame.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = frame

	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0, 1)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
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

function HudController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- começa abaixo da barra do topo
	gui.Parent = playerGui

	local holder = Instance.new("Frame")
	holder.Name = "Counters"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, TOP_MARGIN)
	holder.Size = UDim2.new(1, 0, 0, COUNTER_HEIGHT)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, COUNTER_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder

	energyCounter = createCounter(holder, 1, "⚡ Energia", Color3.fromRGB(255, 220, 70))
	gemsCounter = createCounter(holder, 2, "💎 Gemas", Color3.fromRGB(120, 220, 255))
end

function HudController.Start()
	local data = PlayerState.Get()
	if data then
		render(data, nil)
	end
	PlayerState.Changed:Connect(render)
end

return HudController
