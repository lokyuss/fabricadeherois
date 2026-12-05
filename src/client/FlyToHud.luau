--!strict
-- Ícone que voa de um ponto da tela até um alvo da HUD (ex.: poder comprado indo para o Fusionador).
-- Os controllers registram alvos com RegisterTarget e chamam Fly. Só visual.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local ICON_SIZE = 44
local ARC_HEIGHT = 90 -- px que o ícone sobe antes de descer no alvo

local FlyToHud = {}

local targets: { [string]: GuiObject } = {}
local layer: ScreenGui? = nil

local function getLayer(): ScreenGui
	if layer == nil or layer.Parent == nil then
		local gui = Instance.new("ScreenGui")
		gui.Name = "FlyLayer"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 20 -- por cima das telas
		-- Mesmo espaço de coordenadas das outras telas (todas abaixo da barra do topo).
		gui.IgnoreGuiInset = false
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		layer = gui
	end
	return layer :: ScreenGui
end

function FlyToHud.RegisterTarget(name: string, target: GuiObject)
	targets[name] = target
end

local function centerOf(target: GuiObject): Vector2
	return target.AbsolutePosition + target.AbsoluteSize / 2
end

-- from: centro de onde o ícone sai (AbsolutePosition de um elemento + metade do tamanho).
function FlyToHud.Fly(targetName: string, from: Vector2, icon: string)
	local gui = getLayer()
	local target = targets[targetName]
	local to = if target and target.Parent then centerOf(target) else Vector2.new(gui.AbsoluteSize.X / 2, 30)

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE)
	label.Position = UDim2.fromOffset(from.X, from.Y)
	label.Font = Theme.Fonts.Display
	label.TextSize = 40
	label.Text = icon
	label.Parent = gui

	local peak = Vector2.new((from.X + to.X) / 2, math.min(from.Y, to.Y) - ARC_HEIGHT)
	local up = TweenService:Create(
		label,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(peak.X, peak.Y), TextSize = 52 }
	)
	local down = TweenService:Create(
		label,
		TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.fromOffset(to.X, to.Y), TextSize = 22 }
	)
	up.Completed:Connect(function()
		down:Play()
	end)
	down.Completed:Connect(function()
		label:Destroy()
		if target and target.Parent then
			Theme.Pop(target, 0.25)
		end
	end)
	up:Play()
end

return FlyToHud
