--!strict
-- Tela do Fusionador: escolher 2 ou 3 itens (poderes ou heróis) e pedir a fusão. Fase 2.
-- Abre pelo botão "Fusionador" na lateral esquerda (por enquanto; depois vira um ponto no mapa).
-- O cliente só pede: quem decide o resultado, cobra a taxa e entrega o herói é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Powers = require(ReplicatedStorage.Shared.data.Powers)
local Format = require(script.Parent.Parent.Format)
local FusionFee = require(script.Parent.Parent.FusionFee)
local HeroInfo = require(script.Parent.Parent.HeroInfo)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Rarity = require(script.Parent.Parent.Rarity)
local ServerApi = require(script.Parent.Parent.ServerApi)

local MAX_SLOTS = 3
local MIN_INGREDIENTS = 2
local RESULT_TIMEOUT = 5 -- segundos esperando a resposta antes de liberar o botão de novo

local DARK = Color3.fromRGB(25, 25, 35)
local PANEL = Color3.fromRGB(45, 45, 60)
local BUTTON_ON = Color3.fromRGB(160, 80, 230)
local BUTTON_OFF = Color3.fromRGB(110, 110, 110)
local POWER_COLOR = Color3.fromRGB(255, 220, 70)

type Item = { id: string, name: string, owned: number, isHero: boolean }

local FusionUI = {}

local window: ScreenGui
local slotButtons: { TextButton } = {}
local itemsFrame: ScrollingFrame
local feeLabel: TextLabel
local statusLabel: TextLabel
local fuseButton: TextButton
local selected: { string } = {}
local waitingId = 0 -- muda a cada pedido; 0 = não está esperando resposta

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function newButton(parent: Instance, text: string, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = color
	button.Font = Enum.Font.GothamBold
	button.TextSize = 18
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextWrapped = true
	button.Text = text
	button.Parent = parent
	corner(button, 8)
	return button
end

local function newLabel(parent: Instance, text: string, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = size
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextWrapped = true
	label.Text = text
	label.Parent = parent
	return label
end

local function displayName(id: string): string
	local power = Powers[id]
	return if power then power.name else HeroInfo.GetName(id)
end

-- Poderes (pela ordem de preço) e depois heróis (por nome) que o jogador tem.
local function ownedItems(): { Item }
	local data = PlayerState.Get()
	if data == nil then
		return {}
	end
	local powers: { Item } = {}
	for id, count in data.powers do
		if count > 0 then
			table.insert(powers, { id = id, name = displayName(id), owned = count, isHero = false })
		end
	end
	table.sort(powers, function(a, b)
		local pa, pb = Powers[a.id], Powers[b.id]
		local priceA = if pa then pa.price else 0
		local priceB = if pb then pb.price else 0
		if priceA ~= priceB then
			return priceA < priceB
		end
		return a.name < b.name
	end)
	local heroes: { Item } = {}
	for id, count in data.heroes do
		if count > 0 then
			table.insert(heroes, { id = id, name = displayName(id), owned = count, isHero = true })
		end
	end
	table.sort(heroes, function(a, b)
		return a.name < b.name
	end)
	table.move(heroes, 1, #heroes, #powers + 1, powers)
	return powers
end

local function countSelected(id: string): number
	local count = 0
	for _, chosen in selected do
		if chosen == id then
			count += 1
		end
	end
	return count
end

local function ownedCount(id: string): number
	local data = PlayerState.Get()
	if data == nil then
		return 0
	end
	return data.powers[id] or data.heroes[id] or 0
end

-- Tira da seleção o que o jogador não tem mais (ex.: gastou numa fusão).
local function trimSelection()
	local kept: { string } = {}
	local used: { [string]: number } = {}
	for _, id in selected do
		used[id] = (used[id] or 0) + 1
		if used[id] <= ownedCount(id) then
			table.insert(kept, id)
		end
	end
	selected = kept
end

local refresh: () -> ()

local function refreshSlots()
	for index, slot in slotButtons do
		local id = selected[index]
		if id then
			local rarity = HeroInfo.GetRarity(id)
			slot.Text = displayName(id) .. "\n(tocar para tirar)"
			slot.TextColor3 = if Powers[id] then POWER_COLOR else Rarity.Color(rarity)
			slot.BackgroundColor3 = PANEL
		else
			slot.Text = "vazio"
			slot.TextColor3 = Color3.fromRGB(150, 150, 160)
			slot.BackgroundColor3 = DARK
		end
	end
end

local function refreshItems()
	for _, child in itemsFrame:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local items = ownedItems()
	if #items == 0 then
		statusLabel.Text = "Você ainda não tem poderes. Compre na loja da zona 1!"
	end
	for order, item in items do
		local free = item.owned - countSelected(item.id)
		local button = newButton(itemsFrame, `{item.name}\nx{Format.Number(free)}`, PANEL)
		button.LayoutOrder = order
		button.TextSize = 15
		button.TextColor3 = if item.isHero then Rarity.Color(HeroInfo.GetRarity(item.id)) else POWER_COLOR
		local canAdd = free > 0 and #selected < MAX_SLOTS
		button.AutoButtonColor = canAdd
		button.BackgroundTransparency = if canAdd then 0 else 0.5
		button.Activated:Connect(function()
			if waitingId ~= 0 or #selected >= MAX_SLOTS or item.owned - countSelected(item.id) <= 0 then
				return
			end
			table.insert(selected, item.id)
			refresh()
		end)
	end
end

local function refreshFuseButton()
	local data = PlayerState.Get()
	local fee = FusionFee.For(selected, HeroInfo.GetRarity)
	if #selected < MIN_INGREDIENTS then
		feeLabel.Text = `Escolha {MIN_INGREDIENTS} ou {MAX_SLOTS} itens`
	elseif fee then
		feeLabel.Text = `Taxa: {Format.Number(fee)} Energia`
	else
		feeLabel.Text = "Taxa: o servidor calcula (herói de raridade desconhecida)"
	end

	local enoughEnergy = fee == nil or (data ~= nil and data.energy >= fee)
	local canFuse = waitingId == 0 and #selected >= MIN_INGREDIENTS and enoughEnergy
	fuseButton.Text = if waitingId ~= 0 then "Fundindo..." else "Fundir"
	fuseButton.BackgroundColor3 = if canFuse then BUTTON_ON else BUTTON_OFF
	fuseButton.AutoButtonColor = canFuse
	if #selected >= MIN_INGREDIENTS and not enoughEnergy and waitingId == 0 then
		statusLabel.Text = "Energia insuficiente para a taxa."
	end
end

refresh = function()
	trimSelection()
	refreshSlots()
	refreshItems()
	refreshFuseButton()
end

local function setStatus(text: string, color: Color3?)
	statusLabel.Text = text
	statusLabel.TextColor3 = color or Color3.new(1, 1, 1)
end

local function onFuseClicked()
	if waitingId ~= 0 or #selected < MIN_INGREDIENTS then
		return
	end
	local data = PlayerState.Get()
	local fee = FusionFee.For(selected, HeroInfo.GetRarity)
	if fee and (data == nil or data.energy < fee) then
		return -- botão cinza
	end

	waitingId += 1
	local myId = waitingId
	setStatus("Fundindo...")
	ServerApi.Fuse(table.clone(selected))
	refreshFuseButton()

	-- Se a resposta não chegar (servidor fora do ar), libera o botão de novo.
	task.delay(RESULT_TIMEOUT, function()
		if waitingId == myId then
			waitingId = 0
			setStatus("O servidor não respondeu. Tente de novo.", Color3.fromRGB(255, 120, 120))
			refresh()
		end
	end)
end

-- Mostra o resultado que o servidor mandou pelo Remote FuseResult (contrato no plano da dupla).
local function onFuseResult(result: any)
	waitingId = 0
	local feeText = if type(result.fee) == "number" then `Taxa: {Format.Number(result.fee)} Energia.` else ""
	if result.success == true and type(result.heroId) == "string" then
		local name = if type(result.heroName) == "string" then result.heroName else result.heroId
		local rarity = if type(result.rarity) == "string" then result.rarity else nil
		HeroInfo.Remember(result.heroId, name, rarity)
		if result.isNew == true then
			setStatus(`✨ Herói novo: {name} ({Rarity.Name(rarity)})! {feeText}`, Rarity.Color(rarity))
		else
			setStatus(`Você criou mais um {name} ({Rarity.Name(rarity)}), que já tinha. {feeText}`, Rarity.Color(rarity))
		end
		table.clear(selected)
	elseif result.reason == "invalid" then
		-- A taxa é cobrada mesmo assim; o servidor devolve parte dos ingredientes (refunded).
		local back = {}
		if type(result.refunded) == "table" then
			for _, id in result.refunded do
				if type(id) == "string" then
					table.insert(back, displayName(id))
				end
			end
		end
		local backText = if #back > 0 then ` Voltou: {table.concat(back, ", ")}.` else ""
		setStatus(`Nada aconteceu... {feeText}{backText}`, Color3.fromRGB(255, 180, 90))
		table.clear(selected)
	elseif result.reason == "noEnergy" then
		-- Nada foi gasto: a seleção fica para tentar de novo.
		setStatus(`Energia insuficiente. {feeText}`, Color3.fromRGB(255, 120, 120))
	else
		setStatus("Você não tem esses itens.", Color3.fromRGB(255, 120, 120))
		table.clear(selected)
	end
	refresh()
end

local function setOpen(open: boolean)
	window.Enabled = open
	if open then
		setStatus("")
		refresh()
	end
end

local function buildOpenButton(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FusionButton"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local button = newButton(gui, "🧪 Fusionador", BUTTON_ON)
	button.AnchorPoint = Vector2.new(0, 0.5)
	button.Position = UDim2.new(0, 12, 0.5, 0)
	button.Size = UDim2.fromOffset(150, 44)
	button.Activated:Connect(function()
		setOpen(not window.Enabled)
	end)
end

local function buildWindow(playerGui: Instance)
	window = Instance.new("ScreenGui")
	window.Name = "Fusion"
	window.ResetOnSpawn = false
	window.Enabled = false
	window.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.92, 0.85)
	frame.BackgroundColor3 = DARK
	frame.Parent = window
	corner(frame, 12)

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(480, 430)
	limit.Parent = frame

	local title = newLabel(frame, "Fusionador", 24)
	title.Font = Enum.Font.GothamBlack
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(16, 8)
	title.Size = UDim2.new(1, -70, 0, 32)

	local close = newButton(frame, "X", Color3.fromRGB(200, 70, 70))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 8)
	close.Size = UDim2.fromOffset(36, 36)
	close.Activated:Connect(function()
		setOpen(false)
	end)

	-- Os 3 espaços dos ingredientes.
	local slots = Instance.new("Frame")
	slots.BackgroundTransparency = 1
	slots.Position = UDim2.fromOffset(12, 48)
	slots.Size = UDim2.new(1, -24, 0, 56)
	slots.Parent = frame

	local slotsLayout = Instance.new("UIListLayout")
	slotsLayout.FillDirection = Enum.FillDirection.Horizontal
	slotsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	slotsLayout.Padding = UDim.new(0, 8)
	slotsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotsLayout.Parent = slots

	for index = 1, MAX_SLOTS do
		local slot = newButton(slots, "vazio", DARK)
		slot.LayoutOrder = index
		slot.Size = UDim2.new(1 / MAX_SLOTS, -6, 1, 0)
		slot.TextSize = 15
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromRGB(160, 80, 230)
		stroke.Thickness = 2
		stroke.Parent = slot
		slot.Activated:Connect(function()
			if waitingId == 0 and selected[index] then
				table.remove(selected, index)
				refresh()
			end
		end)
		slotButtons[index] = slot
	end

	feeLabel = newLabel(frame, "", 15)
	feeLabel.Font = Enum.Font.Gotham
	feeLabel.Position = UDim2.fromOffset(12, 110)
	feeLabel.Size = UDim2.new(1, -24, 0, 20)

	itemsFrame = Instance.new("ScrollingFrame")
	itemsFrame.Position = UDim2.fromOffset(12, 136)
	itemsFrame.Size = UDim2.new(1, -24, 1, -136 - 92)
	itemsFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 48)
	itemsFrame.BorderSizePixel = 0
	itemsFrame.ScrollBarThickness = 6
	itemsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	itemsFrame.CanvasSize = UDim2.new()
	itemsFrame.Parent = frame
	corner(itemsFrame, 8)

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = itemsFrame

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(104, 50)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = itemsFrame

	statusLabel = newLabel(frame, "", 15)
	statusLabel.AnchorPoint = Vector2.new(0, 1)
	statusLabel.Position = UDim2.new(0, 12, 1, -54)
	statusLabel.Size = UDim2.new(1, -24, 0, 34)

	local clear = newButton(frame, "Limpar", Color3.fromRGB(80, 80, 95))
	clear.AnchorPoint = Vector2.new(0, 1)
	clear.Position = UDim2.new(0, 12, 1, -10)
	clear.Size = UDim2.new(0.35, -12, 0, 40)
	clear.Activated:Connect(function()
		if waitingId == 0 then
			table.clear(selected)
			setStatus("")
			refresh()
		end
	end)

	fuseButton = newButton(frame, "Fundir", BUTTON_ON)
	fuseButton.AnchorPoint = Vector2.new(1, 1)
	fuseButton.Position = UDim2.new(1, -12, 1, -10)
	fuseButton.Size = UDim2.new(0.65, -12, 0, 40)
	fuseButton.TextSize = 20
	fuseButton.Activated:Connect(onFuseClicked)
end

function FusionUI.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	buildWindow(playerGui)
	buildOpenButton(playerGui)
end

function FusionUI.Start()
	ServerApi.OnFuseResult(onFuseResult)
	PlayerState.Changed:Connect(function()
		if window.Enabled then
			refresh()
		end
	end)
end

return FusionUI
