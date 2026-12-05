--!strict
-- Lojas de poderes (Workspace > Zona<N> > ShopPoint). Fase 1.
-- Abre quando o jogador chega perto de qualquer ShopPoint e mostra só os poderes daquela
-- zona (campo zone do Powers.luau). Fecha ao sair de perto ou no botão X.
-- O cliente só pede a compra: o servidor confere preço, zona liberada e Energia.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Powers = require(ReplicatedStorage.Shared.data.Powers)
local PlayerState = require(script.Parent.Parent.PlayerState)
local ServerApi = require(script.Parent.Parent.ServerApi)
local Format = require(script.Parent.Parent.Format)

-- Som provisório que já vem no Roblox. Para trocar, coloque aqui o id do som novo (rbxassetid://...).
local BUY_SOUND_ID = "rbxasset://sounds/electronicpingshort.wav"

local OPEN_DISTANCE = 12 -- studs até o ShopPoint para a loja abrir
local CHECK_INTERVAL = 0.2 -- segundos entre as checagens de distância
local MAP_WAIT_SECONDS = 10 -- depois disso, avisa se não achou nenhum ShopPoint
local ROW_HEIGHT = 56
local ROW_GAP = 8
local LIST_TOP = 54

local BUTTON_ON = Color3.fromRGB(70, 190, 90)
local BUTTON_OFF = Color3.fromRGB(110, 110, 110)

type Row = {
	power: Powers.Power,
	info: TextLabel,
	button: TextButton,
}

local ShopController = {}

local gui: ScreenGui
local window: Frame
local title: TextLabel
local list: Frame
local buySound: Sound
local rows: { Row } = {}
local currentZone: number? = nil -- zona cujos poderes estão na tela
local dismissedZone: number? = nil -- fechou no X: essa loja só abre de novo depois de sair de perto

local function zonePowers(zone: number): { Powers.Power }
	local result = {}
	for _, power in Powers do
		if power.zone == zone then
			table.insert(result, power)
		end
	end
	table.sort(result, function(a, b)
		if a.price ~= b.price then
			return a.price < b.price
		end
		return a.name < b.name
	end)
	return result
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

-- Troca as linhas da tela para os poderes da zona.
local function showZone(zone: number)
	if currentZone == zone then
		return
	end
	currentZone = zone
	for _, row in rows do
		local frame = row.info.Parent
		if frame then
			frame:Destroy()
		end
	end
	table.clear(rows)
	for order, power in zonePowers(zone) do
		table.insert(rows, createRow(list, power, order))
	end
	title.Text = `Loja da Zona {zone}`
	local listHeight = #rows * ROW_HEIGHT + math.max(#rows - 1, 0) * ROW_GAP
	window.Size = UDim2.fromOffset(380, LIST_TOP + listHeight + 14)
	refresh()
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
		for id in Powers do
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

-- Número da zona do ShopPoint mais perto (dentro de OPEN_DISTANCE), ou nil.
-- Procura em toda pasta "Zona<N>" do Workspace; com StreamingEnabled, peças que
-- ainda não chegaram são só ignoradas até aparecerem.
local function nearestShopZone(): (number?, boolean)
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local foundAny = false
	local bestZone: number? = nil
	local bestDistance = OPEN_DISTANCE
	for _, folder in workspace:GetChildren() do
		local zone = tonumber(string.match(folder.Name, "^Zona(%d+)$"))
		local shopPoint = if zone then folder:FindFirstChild("ShopPoint") else nil
		if zone and shopPoint and shopPoint:IsA("BasePart") then
			foundAny = true
			if root and root:IsA("BasePart") then
				local distance = ((shopPoint :: BasePart).Position - (root :: BasePart).Position).Magnitude
				if distance <= bestDistance then
					bestDistance = distance
					bestZone = zone
				end
			end
		end
	end
	return bestZone, foundAny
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

	window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(380, 270)
	window.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	window.Parent = gui

	local windowCorner = Instance.new("UICorner")
	windowCorner.CornerRadius = UDim.new(0, 12)
	windowCorner.Parent = window

	title = Instance.new("TextLabel")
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
		dismissedZone = currentZone
		setOpen(false)
	end)

	list = Instance.new("Frame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(12, LIST_TOP)
	list.Size = UDim2.new(1, -24, 1, -LIST_TOP - 12)
	list.BackgroundTransparency = 1
	list.Parent = window

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
end

function ShopController.Start()
	PlayerState.Changed:Connect(onDataChanged)

	local startedAt = os.clock()
	local warned = false
	while true do
		local zone, foundAny = nearestShopZone()
		if not foundAny and not warned and os.clock() - startedAt > MAP_WAIT_SECONDS then
			warned = true
			warn("[ShopController] Nenhum Workspace > Zona<N> > ShopPoint encontrado (ainda). A loja não abre.")
		end

		if zone and #zonePowers(zone) > 0 then
			if zone ~= dismissedZone then
				showZone(zone)
				setOpen(true)
			end
		else
			dismissedZone = nil
			setOpen(false)
		end
		task.wait(CHECK_INTERVAL)
	end
end

return ShopController
