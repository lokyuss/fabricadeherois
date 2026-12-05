--!strict
-- HUD: pílulas de Energia e Gemas no topo central da tela. Fase 1.
-- Atualiza pelo PlayerState.Changed e dá um "pulo" quando o valor sobe.
--
-- Fica no topo central porque o canto esquerdo é do chat e o direito é do botão
-- do jogador e da lista de jogadores. A barra do topo é descontada pelo próprio
-- ScreenGui (IgnoreGuiInset = false), que também acompanha a barra maior do celular.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local FlyToHud = require(script.Parent.Parent.FlyToHud)
local Format = require(script.Parent.Parent.Format)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Theme = require(script.Parent.Parent.Theme)

type Pill = {
	frame: Frame,
	value: TextLabel,
	color: Color3,
}

local TOP_MARGIN = 8 -- espaço abaixo da barra do topo
local PILL_HEIGHT = 44
local PILL_GAP = 10

local HudController = {}

local energyPill: Pill
local gemsPill: Pill

-- Pílula arredondada: bolinha com ícone à esquerda e número grande.
local function createPill(parent: Instance, order: number, icon: string, border: Color3, textColor: Color3): Pill
	local frame = Instance.new("Frame")
	frame.Name = icon
	frame.Size = UDim2.fromOffset(0, PILL_HEIGHT)
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.BackgroundColor3 = Theme.Colors.Panel
	frame.LayoutOrder = order
	frame.Parent = parent
	Theme.Corner(frame, UDim.new(1, 0))
	Theme.Stroke(frame, border, 3)

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 16)
	padding.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local badge = Instance.new("TextLabel")
	badge.LayoutOrder = 1
	badge.Size = UDim2.fromOffset(PILL_HEIGHT - 10, PILL_HEIGHT - 10)
	badge.BackgroundColor3 = border
	badge.Font = Theme.Fonts.Body
	badge.TextSize = 20
	badge.Text = icon
	badge.Parent = frame
	Theme.Corner(badge, UDim.new(1, 0))

	local value = Theme.Title(frame, "0", 26, textColor)
	value.LayoutOrder = 2
	value.Size = UDim2.fromOffset(0, PILL_HEIGHT)
	value.AutomaticSize = Enum.AutomaticSize.X

	return { frame = frame, value = value, color = textColor }
end

local function celebrate(pill: Pill)
	Theme.Pop(pill.frame, 0.15)
	pill.value.TextColor3 = Theme.Colors.Text
	TweenService:Create(pill.value, TweenInfo.new(0.35), { TextColor3 = pill.color }):Play()
end

local function setValue(pill: Pill, value: number, oldValue: number?)
	pill.value.Text = Format.Number(value)
	if oldValue ~= nil and value > oldValue then
		celebrate(pill)
	end
end

local function render(data: PlayerState.PlayerData, old: PlayerState.PlayerData?)
	setValue(energyPill, data.energy, if old then old.energy else nil)
	setValue(gemsPill, data.gems, if old then old.gems else nil)
end

function HudController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- começa abaixo da barra do topo
	gui.Parent = playerGui

	local holder = Instance.new("Frame")
	holder.Name = "Pills"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, TOP_MARGIN)
	holder.Size = UDim2.new(1, 0, 0, PILL_HEIGHT)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, PILL_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder

	energyPill = createPill(holder, 1, Theme.Icons.Energy, Theme.Colors.Energy, Theme.Colors.Energy)
	gemsPill = createPill(holder, 2, Theme.Icons.Gems, Theme.Colors.GemBorder, Theme.Colors.GemText)

	FlyToHud.RegisterTarget("Energy", energyPill.frame)
	FlyToHud.RegisterTarget("Gems", gemsPill.frame)
end

function HudController.Start()
	local data = PlayerState.Get()
	if data then
		render(data, nil)
	end
	PlayerState.Changed:Connect(render)
end

return HudController
