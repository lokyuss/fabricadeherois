--!strict
-- HUD: contador de Energia e Gemas no canto da tela. Fase 1.
-- Atualiza pelo PlayerState.Changed e dá um "pulo" quando o valor sobe.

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

local HudController = {}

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

function HudController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local holder = Instance.new("Frame")
	holder.Name = "Counters"
	holder.Position = UDim2.fromOffset(12, 12)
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
	local data = PlayerState.Get()
	if data then
		render(data, nil)
	end
	PlayerState.Changed:Connect(render)
end

return HudController
