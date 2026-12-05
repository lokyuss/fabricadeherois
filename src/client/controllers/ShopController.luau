--!strict
-- Loja da zona 1 (Workspace > Zona1 > ShopPoint). Fase 1.
-- Abre quando o jogador chega perto, fecha ao sair de perto ou no botão X.
-- O cliente só pede a compra: o servidor confere preço, zona e Energia.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Powers = require(ReplicatedStorage.Shared.data.Powers)
local PlayerState = require(script.Parent.Parent.PlayerState)
local ServerApi = require(script.Parent.Parent.ServerApi)
local Format = require(script.Parent.Parent.Format)

-- Som provisório que já vem no Roblox. Para trocar, coloque aqui o id do som novo (rbxassetid://...).
local BUY_SOUND_ID = "rbxasset://sounds/electronicpingshort.wav"

local SHOP_ZONE = 1
local OPEN_DISTANCE = 12 -- studs até o ShopPoint para a loja abrir
local CHECK_INTERVAL = 0.2 -- segundos entre as checagens de distância
local MAP_WAIT_SECONDS = 10

local BUTTON_ON = Color3.fromRGB(70, 190, 90)
local BUTTON_OFF = Color3.fromRGB(110, 110, 110)

type Row = {
	power: Powers.Power,
	info: TextLabel,
	button: TextButton,
}

local ShopController = {}

local gui: ScreenGui
local buySound: Sound
local rows: { Row } = {}
local dismissed = false -- fechou no X: só abre de novo depois de sair de perto

local function shopPowers(): { Powers.Power }
	local list = {}
	for _, power in Powers do
		if power.zone == SHOP_ZONE then
			table.insert(list, power)
		end
	end
	table.sort(list, function(a, b)
		if a.price ~= b.price then
			return a.price < b.price
		end
		return a.name < b.name
	end)
	return list
end

local function refresh()
	local data = PlayerState.Get()
	local energy = if data then data.energy else 0
	for _, row in rows do
		local owned = if data then data.powers[row.power.id] or 0 else 0
		row.info.Text = `Preço: {Format.Number(row.power.price)} Energia  ·  Você tem: {Format.Number(owned)}`
		local canBuy = data ~= nil and energy >= row.power.price
		row.button.BackgroundColor3 = if canBuy then BUTTON_ON else BUTTON_OFF
		row.button.AutoButtonColor = canBuy
		row.button.TextTransparency = if canBuy then 0 else 0.4
	end
end

local function createRow(parent: Instance, power: Powers.Power, order: number): Row
	local frame = Instance.new("Frame")
	frame.Name = power.id
	frame.Size = UDim2.new(1, 0, 0, 56)
	frame.BackgroundColor3 = Color3.fromRGB(45, 45, 60)
	frame.LayoutOrder = order
	frame.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local name = Instance.new("TextLabel")
	name.Position = UDim2.fromOffset(12, 6)
	name.Size = UDim2.new(1, -130, 0, 24)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.GothamBold
	name.TextSize = 20
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = Color3.new(1, 1, 1)
	name.Text = power.name
	name.Parent = frame

	local info = Instance.new("TextLabel")
	info.Position = UDim2.fromOffset(12, 30)
	info.Size = UDim2.new(1, -130, 0, 20)
	info.BackgroundTransparency = 1
	info.Font = Enum.Font.Gotham
	info.TextSize = 14
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextColor3 = Color3.fromRGB(210, 210, 220)
	info.Parent = frame

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -10, 0.5, 0)
	button.Size = UDim2.fromOffset(100, 38)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 18
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = "Comprar"
	button.Parent = frame

	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 8)
	buttonCorner.Parent = button

	button.Activated:Connect(function()
		local data = PlayerState.Get()
		if data == nil or data.energy < power.price then
			return -- botão cinza: não dá para comprar
		end
		ServerApi.BuyPower(power.id)
	end)

	return { power = power, info = info, button = button }
end

local function setOpen(open: boolean)
	if gui.Enabled ~= open then
		gui.Enabled = open
		if open then
			refresh()
		end
	end
end

-- Toca o som quando o servidor confirma a compra (o poder chegou).
local function onDataChanged(new: PlayerState.PlayerData, old: PlayerState.PlayerData?)
	if old then
		for _, row in rows do
			local id = row.power.id
			if (new.powers[id] or 0) > (old.powers[id] or 0) then
				buySound:Play()
				break
			end
		end
	end
	if gui.Enabled then
		refresh()
	end
end

local function isNearShop(zone: Instance): boolean
	local shopPoint = zone:FindFirstChild("ShopPoint")
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if shopPoint == nil or not shopPoint:IsA("BasePart") or root == nil or not root:IsA("BasePart") then
		return false
	end
	return ((shopPoint :: BasePart).Position - (root :: BasePart).Position).Magnitude <= OPEN_DISTANCE
end

function ShopController.Init()
	buySound = Instance.new("Sound")
	buySound.Name = "ShopBuy"
	buySound.SoundId = BUY_SOUND_ID
	buySound.Volume = 0.6
	buySound.Parent = SoundService

	gui = Instance.new("ScreenGui")
	gui.Name = "Shop"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(380, 270)
	window.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	window.Parent = gui

	local windowCorner = Instance.new("UICorner")
	windowCorner.CornerRadius = UDim.new(0, 12)
	windowCorner.Parent = window

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(16, 10)
	title.Size = UDim2.new(1, -70, 0, 32)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 24
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = "Loja de Poderes"
	title.Parent = window

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Size = UDim2.fromOffset(36, 36)
	close.BackgroundColor3 = Color3.fromRGB(200, 70, 70)
	close.Font = Enum.Font.GothamBold
	close.TextSize = 20
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Text = "X"
	close.Parent = window

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 8)
	closeCorner.Parent = close

	close.Activated:Connect(function()
		dismissed = true
		setOpen(false)
	end)

	local list = Instance.new("Frame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(12, 54)
	list.Size = UDim2.new(1, -24, 1, -66)
	list.BackgroundTransparency = 1
	list.Parent = window

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	for order, power in shopPowers() do
		table.insert(rows, createRow(list, power, order))
	end
end

function ShopController.Start()
	PlayerState.Changed:Connect(onDataChanged)

	local zone = workspace:WaitForChild("Zona1", MAP_WAIT_SECONDS)
	if zone == nil then
		warn("[ShopController] Workspace > Zona1 não encontrada. A loja fica desligada.")
		return
	end
	if zone:WaitForChild("ShopPoint", MAP_WAIT_SECONDS) == nil then
		-- Continua checando: com StreamingEnabled a peça pode aparecer mais tarde.
		warn("[ShopController] Workspace > Zona1 > ShopPoint não encontrado (ainda).")
	end

	while true do
		if isNearShop(zone) then
			if not dismissed then
				setOpen(true)
			end
		else
			dismissed = false
			setOpen(false)
		end
		task.wait(CHECK_INTERVAL)
	end
end

return ShopController
