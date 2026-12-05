--!strict
-- Lojas de poderes (Workspace > Zona<N> > ShopPoint). Fase 1.
-- Abre quando o jogador chega perto de qualquer ShopPoint e mostra só os poderes daquela
-- zona (campo zone do Powers.luau). Fecha ao sair de perto ou no botão X.
-- O cliente só pede a compra: o servidor confere preço, zona liberada e Energia.
-- Quando a compra chega, o ícone do poder voa até o botão do Fusionador na HUD.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Powers = require(ReplicatedStorage.Shared.data.Powers)
local FlyToHud = require(script.Parent.Parent.FlyToHud)
local Format = require(script.Parent.Parent.Format)
local PlayerState = require(script.Parent.Parent.PlayerState)
local ServerApi = require(script.Parent.Parent.ServerApi)
local Theme = require(script.Parent.Parent.Theme)

-- Som provisório que já vem no Roblox. Para trocar, coloque aqui o id do som novo (rbxassetid://...).
local BUY_SOUND_ID = "rbxasset://sounds/electronicpingshort.wav"

local OPEN_DISTANCE = 12 -- studs até o ShopPoint para a loja abrir
local CHECK_INTERVAL = 0.2 -- segundos entre as checagens de distância
local MAP_WAIT_SECONDS = 10 -- depois disso, avisa se não achou nenhum ShopPoint
local WINDOW_WIDTH = 400
local ROW_HEIGHT = 68
local ROW_GAP = 10
local LIST_TOP = 64

type Row = {
	power: Powers.Power,
	frame: Frame,
	icon: TextLabel,
	info: TextLabel,
	button: Theme.Button,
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
		row.info.Text = `Você tem: {Format.Number(owned)}`
		row.button.SetEnabled(data ~= nil and energy >= row.power.price)
	end
end

local function createRow(parent: Instance, power: Powers.Power, order: number): Row
	local frame = Instance.new("Frame")
	frame.Name = power.id
	frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	frame.BackgroundColor3 = Theme.Colors.Dark
	frame.LayoutOrder = order
	frame.Parent = parent
	Theme.Corner(frame)

	local icon = Instance.new("TextLabel")
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 10, 0.5, 0)
	icon.Size = UDim2.fromOffset(48, 48)
	icon.BackgroundColor3 = Theme.Colors.Panel
	icon.Font = Theme.Fonts.Body
	icon.TextSize = 28
	icon.Text = Theme.PowerIcon(power.id)
	icon.Parent = frame
	Theme.Corner(icon, UDim.new(1, 0))
	Theme.Stroke(icon, Theme.Colors.Energy, 2)

	local name = Theme.Text(frame, power.name, 20)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Position = UDim2.fromOffset(70, 8)
	name.Size = UDim2.new(1, -210, 0, 24)

	local price = Theme.Text(frame, `{Theme.Icons.Energy} {Format.Number(power.price)}`, 16, Theme.Colors.Energy)
	price.TextXAlignment = Enum.TextXAlignment.Left
	price.Position = UDim2.fromOffset(70, 34)
	price.Size = UDim2.fromOffset(70, 22)

	local info = Theme.Text(frame, "", 14, Theme.Colors.TextSecondary)
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.Position = UDim2.fromOffset(144, 34)
	info.Size = UDim2.new(1, -284, 0, 22)

	local button = Theme.Button(frame, "Comprar", Theme.Colors.Gold)
	button.Frame.AnchorPoint = Vector2.new(1, 0.5)
	button.Frame.Position = UDim2.new(1, -10, 0.5, 0)
	button.Frame.Size = UDim2.fromOffset(120, 48)
	button.Activated:Connect(function()
		local data = PlayerState.Get()
		if data == nil or data.energy < power.price then
			return
		end
		ServerApi.BuyPower(power.id)
	end)

	return { power = power, frame = frame, icon = icon, info = info, button = button }
end

-- Troca as linhas da tela para os poderes da zona.
local function showZone(zone: number)
	if currentZone == zone then
		return
	end
	currentZone = zone
	for _, row in rows do
		row.frame:Destroy()
	end
	table.clear(rows)
	for order, power in zonePowers(zone) do
		table.insert(rows, createRow(list, power, order))
	end
	title.Text = Theme.Upper(`Loja da Zona {zone}`)
	local listHeight = #rows * ROW_HEIGHT + math.max(#rows - 1, 0) * ROW_GAP
	window.Size = UDim2.fromOffset(WINDOW_WIDTH, LIST_TOP + listHeight + 16)
	refresh()
end

local function setOpen(open: boolean)
	if gui.Enabled ~= open then
		gui.Enabled = open
		if open then
			refresh()
			Theme.Pop(window, 0.08)
		end
	end
end

-- O poder chegou (o servidor confirmou a compra): som e ícone voando até a HUD.
local function celebratePurchase(powerId: string)
	buySound:Play()
	local from: Vector2
	local row: Row? = nil
	for _, candidate in rows do
		if candidate.power.id == powerId then
			row = candidate
		end
	end
	if row and gui.Enabled then
		Theme.Pop(row.frame, 0.06)
		from = row.icon.AbsolutePosition + row.icon.AbsoluteSize / 2
	else
		from = window.AbsolutePosition + window.AbsoluteSize / 2
	end
	FlyToHud.Fly("Powers", from, Theme.PowerIcon(powerId))
end

local function onDataChanged(new: PlayerState.PlayerData, old: PlayerState.PlayerData?)
	if old then
		for id in Powers do
			if (new.powers[id] or 0) > (old.powers[id] or 0) then
				celebratePurchase(id)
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

	window = Theme.Panel(gui)
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(WINDOW_WIDTH, 300)

	title = Theme.Title(window, "Loja de Poderes", 30, Theme.Colors.Gold)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(18, 12)
	title.Size = UDim2.new(1, -80, 0, 40)

	local close = Theme.Button(window, "X", Theme.Colors.Dark)
	close.Frame.AnchorPoint = Vector2.new(1, 0)
	close.Frame.Position = UDim2.new(1, -12, 0, 12)
	close.Frame.Size = UDim2.fromOffset(42, 42)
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
