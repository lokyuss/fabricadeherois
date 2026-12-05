--!strict
-- Identidade visual da interface: cores, fontes e peças prontas (painel, título, texto, botão).
-- Todas as telas usam este módulo. Para mudar o visual do jogo inteiro, mude aqui.

local TweenService = game:GetService("TweenService")

local Theme = {}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

Theme.Colors = {
	Panel = hex("#121A3A"), -- fundo dos painéis
	Dark = hex("#0B1026"), -- fundo escuro, contornos
	Text = hex("#E8ECFF"),
	TextSecondary = hex("#B8C1E8"),
	Energy = hex("#3DD6FF"), -- tudo o que é Energia
	Gold = hex("#FFC83D"), -- ações principais e comemorações
	GemBorder = hex("#B05CFF"),
	GemText = hex("#D7AEFF"),
	DisabledFace = hex("#28305C"), -- botão que não dá para usar (sem caixa cinza)
	DisabledText = hex("#7C87BA"),
}

Theme.Fonts = {
	Display = Enum.Font.LuckiestGuy, -- títulos, números grandes e onomatopeias (sempre em maiúsculas)
	Body = Enum.Font.FredokaOne, -- textos e botões
}

Theme.Icons = {
	Energy = "⚡",
	Gems = "💎",
	Fusion = "🧪",
}

-- Ícone de cada poder base (enquanto não temos imagens próprias).
local POWER_ICONS: { [string]: string } = {
	Fogo = "🔥",
	Gelo = "❄️",
	Vento = "🌪️",
	Terra = "🪨",
	Raio = "🌩️",
	Metal = "⚙️",
	Luz = "☀️",
	Sombra = "🌑",
}

function Theme.PowerIcon(powerId: string): string
	return POWER_ICONS[powerId] or "✨"
end

local SHADOW_DEPTH = 4 -- altura da faixa escura embaixo dos botões (e quanto eles afundam)
local STROKE_THICKNESS = 3

-- Cor de texto legível sobre um fundo (escuro em fundos claros como ouro e ciano).
function Theme.TextOn(background: Color3): Color3
	local luminance = 0.299 * background.R + 0.587 * background.G + 0.114 * background.B
	return if luminance > 0.55 then Theme.Colors.Dark else Theme.Colors.Text
end

function Theme.Corner(parent: Instance, radius: UDim?): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or UDim.new(0, 14)
	corner.Parent = parent
	return corner
end

function Theme.Stroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.Colors.Dark
	stroke.Thickness = thickness or STROKE_THICKNESS
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	if parent:IsA("GuiButton") or parent:IsA("Frame") or parent:IsA("ScrollingFrame") or parent:IsA("ImageLabel") then
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	stroke.Parent = parent
	return stroke
end

-- Painel arredondado com contorno escuro.
function Theme.Panel(parent: Instance, color: Color3?): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color or Theme.Colors.Panel
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Theme.Corner(frame, UDim.new(0, 18))
	Theme.Stroke(frame, Theme.Colors.Dark, STROKE_THICKNESS)
	return frame
end

-- Maiúsculas que também convertem os acentos do português (string.upper só faz A-Z).
local ACCENT_UPPER: { [string]: string } = {
	["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê",
	["í"] = "Í", ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ç"] = "Ç",
}

function Theme.Upper(text: string): string
	local upper = string.upper(text)
	for lower, capital in ACCENT_UPPER do
		upper = string.gsub(upper, lower, capital)
	end
	return upper
end

-- Texto em LuckiestGuy, maiúsculo, com contorno escuro de 3 px.
function Theme.Title(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Theme.Fonts.Display
	label.TextSize = size
	label.TextColor3 = color or Theme.Colors.Text
	label.Text = Theme.Upper(text)
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.Dark
	stroke.Thickness = STROKE_THICKNESS
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	return label
end

-- Texto comum em FredokaOne.
function Theme.Text(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Theme.Fonts.Body
	label.TextSize = size
	label.TextColor3 = color or Theme.Colors.Text
	label.TextWrapped = true
	label.Text = text
	label.Parent = parent
	return label
end

-- "Pulo" rápido de um elemento (UIScale), para comemorar uma mudança.
function Theme.Pop(target: GuiObject, amount: number?)
	local scale = target:FindFirstChild("PopScale") :: UIScale?
	if scale == nil then
		local newScale = Instance.new("UIScale")
		newScale.Name = "PopScale"
		newScale.Parent = target
		scale = newScale
	end
	local popScale = scale :: UIScale
	popScale.Scale = 1 + (amount or 0.15)
	local info = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(popScale, info, { Scale = 1 }):Play()
end

export type Button = {
	Frame: Frame, -- posicione e dimensione por aqui
	Face: TextButton,
	Activated: RBXScriptSignal, -- só dispara com o botão ligado
	SetEnabled: (enabled: boolean) -> (),
	IsEnabled: () -> boolean,
	SetText: (text: string) -> (),
	SetColor: (color: Color3) -> (),
}

-- Botão "gordo": face arredondada sobre uma faixa mais escura (sombra).
-- Ao tocar, afunda SHADOW_DEPTH px; ao soltar, volta com um pulo.
function Theme.Button(parent: Instance, text: string, color: Color3?): Button
	local baseColor = color or Theme.Colors.Gold
	local enabled = true
	local pressed = false
	local activatedEvent = Instance.new("BindableEvent")

	local frame = Instance.new("Frame")
	frame.Name = "Button"
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromOffset(140, 48)
	frame.Parent = parent
	Theme.Corner(frame)

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.AutoButtonColor = false
	face.BorderSizePixel = 0
	face.Size = UDim2.new(1, 0, 1, -SHADOW_DEPTH)
	face.Font = Theme.Fonts.Body
	face.TextSize = 20
	face.TextWrapped = true
	face.Text = text
	face.Parent = frame
	Theme.Corner(face)

	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Transparency = NumberSequence.new(0, 0)
	shine.Parent = face

	local function paint()
		local faceColor = if enabled then baseColor else Theme.Colors.DisabledFace
		face.BackgroundColor3 = faceColor
		face.TextColor3 = if enabled then Theme.TextOn(faceColor) else Theme.Colors.DisabledText
		frame.BackgroundColor3 = faceColor:Lerp(Color3.new(0, 0, 0), 0.4)
		shine.Color = ColorSequence.new(faceColor:Lerp(Color3.new(1, 1, 1), 0.18), faceColor)
	end
	paint()

	local function release()
		if not pressed then
			return
		end
		pressed = false
		TweenService:Create(face, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(0, 0),
		}):Play()
	end

	face.InputBegan:Connect(function(input)
		local isPress = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		if isPress and enabled then
			pressed = true
			face.Position = UDim2.fromOffset(0, SHADOW_DEPTH)
		end
	end)
	face.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			release()
		end
	end)
	face.MouseLeave:Connect(release)
	face.Activated:Connect(function()
		if enabled then
			activatedEvent:Fire()
		end
	end)

	return {
		Frame = frame,
		Face = face,
		Activated = activatedEvent.Event,
		SetEnabled = function(value: boolean)
			if enabled ~= value then
				enabled = value
				paint()
			end
		end,
		IsEnabled = function()
			return enabled
		end,
		SetText = function(value: string)
			face.Text = value
		end,
		SetColor = function(value: Color3)
			baseColor = value
			paint()
		end,
	}
end

return Theme
