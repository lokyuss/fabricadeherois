--!strict
-- Tela do Fusionador: escolher 2 ou 3 itens (poderes ou heróis) e pedir a fusão. Fase 2.
-- Abre pelo botão "Fusionador" na lateral esquerda da HUD (por enquanto; depois vira um ponto no mapa).
-- O cliente só pede: quem decide o resultado, cobra a taxa e entrega o herói é o servidor.
-- O resultado chega pelo Remote FuseResult (contrato no plano da dupla).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Powers = require(ReplicatedStorage.Shared.data.Powers)
local FlyToHud = require(script.Parent.Parent.FlyToHud)
local Format = require(script.Parent.Parent.Format)
local FusionFee = require(script.Parent.Parent.FusionFee)
local HeroInfo = require(script.Parent.Parent.HeroInfo)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Rarity = require(script.Parent.Parent.Rarity)
local ServerApi = require(script.Parent.Parent.ServerApi)
local Theme = require(script.Parent.Parent.Theme)

local MAX_SLOTS = 3
local MIN_INGREDIENTS = 2
local RESULT_TIMEOUT = 5 -- segundos esperando a resposta antes de liberar o botão de novo
local ERROR_COLOR = Rarity.Colors.Mitico

type Item = { id: string, name: string, owned: number, isHero: boolean }

local FusionUI = {}

local window: ScreenGui
local panel: Frame
local slotButtons: { Theme.Button } = {}
local itemsFrame: ScrollingFrame
local itemButtons: { Frame } = {}
local feeLabel: TextLabel
local statusLabel: TextLabel
local fuseButton: Theme.Button
local selected: { string } = {}
local waitingId = 0 -- muda a cada pedido; 0 = não está esperando resposta

local function displayName(id: string): string
	local power = Powers[id]
	return if power then power.name else HeroInfo.GetName(id)
end

local function iconFor(id: string): string
	return if Powers[id] then Theme.PowerIcon(id) else "🦸"
end

local function colorFor(id: string): Color3
	return if Powers[id] then Theme.Colors.Energy else Rarity.Color(HeroInfo.GetRarity(id))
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

local function setStatus(text: string, color: Color3?)
	statusLabel.Text = text
	statusLabel.TextColor3 = color or Theme.Colors.Text
end

local refresh: () -> ()

local function refreshSlots()
	for index, slot in slotButtons do
		local id = selected[index]
		local stroke = slot.Frame:FindFirstChildOfClass("UIStroke")
		if id then
			slot.SetText(`{iconFor(id)}\n{displayName(id)}`)
			slot.SetColor(Theme.Colors.Panel)
			if stroke then
				stroke.Color = colorFor(id)
			end
		else
			slot.SetText("+")
			slot.SetColor(Theme.Colors.Dark)
			if stroke then
				stroke.Color = Theme.Colors.Gold
			end
		end
	end
end

local function refreshItems()
	for _, frame in itemButtons do
		frame:Destroy()
	end
	table.clear(itemButtons)

	local items = ownedItems()
	if #items == 0 and waitingId == 0 then
		setStatus("Você ainda não tem poderes. Compre na loja!", Theme.Colors.TextSecondary)
	end
	for order, item in items do
		local free = item.owned - countSelected(item.id)
		local button = Theme.Button(itemsFrame, `{iconFor(item.id)} {item.name}\nx{Format.Number(free)}`, Theme.Colors.Panel)
		button.Frame.LayoutOrder = order
		button.Face.TextSize = 15
		Theme.Stroke(button.Frame, colorFor(item.id), 2)
		button.SetEnabled(free > 0 and #selected < MAX_SLOTS and waitingId == 0)
		button.Activated:Connect(function()
			if waitingId ~= 0 or #selected >= MAX_SLOTS or item.owned - countSelected(item.id) <= 0 then
				return
			end
			table.insert(selected, item.id)
			refresh()
			local slot = slotButtons[#selected]
			if slot then
				Theme.Pop(slot.Frame, 0.12)
			end
		end)
		table.insert(itemButtons, button.Frame)
	end
end

local function refreshFuseButton()
	local data = PlayerState.Get()
	local fee = FusionFee.For(selected, HeroInfo.GetRarity)
	if #selected < MIN_INGREDIENTS then
		feeLabel.Text = `Escolha {MIN_INGREDIENTS} ou {MAX_SLOTS} itens`
		feeLabel.TextColor3 = Theme.Colors.TextSecondary
	elseif fee then
		feeLabel.Text = `Taxa: {Theme.Icons.Energy} {Format.Number(fee)}`
		feeLabel.TextColor3 = Theme.Colors.Energy
	else
		feeLabel.Text = "Taxa: o servidor calcula (herói de raridade desconhecida)"
		feeLabel.TextColor3 = Theme.Colors.TextSecondary
	end

	local enoughEnergy = fee == nil or (data ~= nil and data.energy >= fee)
	fuseButton.SetText(if waitingId ~= 0 then "Fundindo..." else "Fundir!")
	fuseButton.SetEnabled(waitingId == 0 and #selected >= MIN_INGREDIENTS and enoughEnergy)
	if #selected >= MIN_INGREDIENTS and not enoughEnergy and waitingId == 0 then
		setStatus("Energia insuficiente para a taxa.", ERROR_COLOR)
	end
end

refresh = function()
	trimSelection()
	refreshSlots()
	refreshItems()
	refreshFuseButton()
end

local function onFuseClicked()
	if waitingId ~= 0 or #selected < MIN_INGREDIENTS then
		return
	end
	local data = PlayerState.Get()
	local fee = FusionFee.For(selected, HeroInfo.GetRarity)
	if fee and (data == nil or data.energy < fee) then
		return
	end

	waitingId += 1
	local myId = waitingId
	setStatus("Fundindo...", Theme.Colors.TextSecondary)
	ServerApi.Fuse(table.clone(selected))
	refresh()

	-- Se a resposta não chegar (servidor fora do ar), libera o botão de novo.
	task.delay(RESULT_TIMEOUT, function()
		if waitingId == myId then
			waitingId = 0
			setStatus("O servidor não respondeu. Tente de novo.", ERROR_COLOR)
			refresh()
		end
	end)
end

-- Mostra o resultado que o servidor mandou pelo Remote FuseResult.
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
		Theme.Pop(panel, 0.06)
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
		setStatus(`Nada aconteceu... {feeText}{backText}`, Theme.Colors.Gold)
		table.clear(selected)
	elseif result.reason == "noEnergy" then
		-- Nada foi gasto: a seleção fica para tentar de novo.
		setStatus(`Energia insuficiente. {feeText}`, ERROR_COLOR)
	else
		setStatus("Você não tem esses itens.", ERROR_COLOR)
		table.clear(selected)
	end
	refresh()
end

local function setOpen(open: boolean)
	window.Enabled = open
	if open then
		setStatus("")
		refresh()
		Theme.Pop(panel, 0.08)
	end
end

local function buildOpenButton(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FusionButton"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local button = Theme.Button(gui, `{Theme.Icons.Fusion} Fusionador`, Theme.Colors.Gold)
	button.Frame.AnchorPoint = Vector2.new(0, 0.5)
	button.Frame.Position = UDim2.new(0, 12, 0.5, 0)
	button.Frame.Size = UDim2.fromOffset(170, 52)
	button.Activated:Connect(function()
		setOpen(not window.Enabled)
	end)
	-- Os poderes comprados na loja voam até aqui.
	FlyToHud.RegisterTarget("Powers", button.Frame)
end

local function buildWindow(playerGui: Instance)
	window = Instance.new("ScreenGui")
	window.Name = "Fusion"
	window.ResetOnSpawn = false
	window.Enabled = false
	window.Parent = playerGui

	panel = Theme.Panel(window)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.92, 0.85)

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(500, 460)
	limit.Parent = panel

	local title = Theme.Title(panel, "Fusionador", 32, Theme.Colors.Gold)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(18, 10)
	title.Size = UDim2.new(1, -80, 0, 40)

	local close = Theme.Button(panel, "X", Theme.Colors.Dark)
	close.Frame.AnchorPoint = Vector2.new(1, 0)
	close.Frame.Position = UDim2.new(1, -12, 0, 10)
	close.Frame.Size = UDim2.fromOffset(42, 42)
	close.Activated:Connect(function()
		setOpen(false)
	end)

	-- Os 3 espaços dos ingredientes.
	local slots = Instance.new("Frame")
	slots.BackgroundTransparency = 1
	slots.Position = UDim2.fromOffset(14, 58)
	slots.Size = UDim2.new(1, -28, 0, 64)
	slots.Parent = panel

	local slotsLayout = Instance.new("UIListLayout")
	slotsLayout.FillDirection = Enum.FillDirection.Horizontal
	slotsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	slotsLayout.Padding = UDim.new(0, 10)
	slotsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotsLayout.Parent = slots

	for index = 1, MAX_SLOTS do
		local slot = Theme.Button(slots, "+", Theme.Colors.Dark)
		slot.Frame.LayoutOrder = index
		slot.Frame.Size = UDim2.new(1 / MAX_SLOTS, -7, 1, 0)
		slot.Face.TextSize = 16
		Theme.Stroke(slot.Frame, Theme.Colors.Gold, 2)
		slot.Activated:Connect(function()
			if waitingId == 0 and selected[index] then
				table.remove(selected, index)
				refresh()
			end
		end)
		slotButtons[index] = slot
	end

	feeLabel = Theme.Text(panel, "", 16, Theme.Colors.TextSecondary)
	feeLabel.Position = UDim2.fromOffset(14, 128)
	feeLabel.Size = UDim2.new(1, -28, 0, 22)

	itemsFrame = Instance.new("ScrollingFrame")
	itemsFrame.Position = UDim2.fromOffset(14, 156)
	itemsFrame.Size = UDim2.new(1, -28, 1, -156 - 104)
	itemsFrame.BackgroundColor3 = Theme.Colors.Dark
	itemsFrame.BorderSizePixel = 0
	itemsFrame.ScrollBarThickness = 6
	itemsFrame.ScrollBarImageColor3 = Theme.Colors.TextSecondary
	itemsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	itemsFrame.CanvasSize = UDim2.new()
	itemsFrame.Parent = panel
	Theme.Corner(itemsFrame)

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.Parent = itemsFrame

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(108, 58)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = itemsFrame

	statusLabel = Theme.Text(panel, "", 16)
	statusLabel.AnchorPoint = Vector2.new(0, 1)
	statusLabel.Position = UDim2.new(0, 14, 1, -66)
	statusLabel.Size = UDim2.new(1, -28, 0, 36)

	local clear = Theme.Button(panel, "Limpar", Theme.Colors.Panel)
	clear.Frame.AnchorPoint = Vector2.new(0, 1)
	clear.Frame.Position = UDim2.new(0, 14, 1, -12)
	clear.Frame.Size = UDim2.new(0.35, -14, 0, 50)
	Theme.Stroke(clear.Frame, Theme.Colors.TextSecondary, 2)
	clear.Activated:Connect(function()
		if waitingId == 0 then
			table.clear(selected)
			setStatus("")
			refresh()
		end
	end)

	fuseButton = Theme.Button(panel, "Fundir!", Theme.Colors.Gold)
	fuseButton.Frame.AnchorPoint = Vector2.new(1, 1)
	fuseButton.Frame.Position = UDim2.new(1, -14, 1, -12)
	fuseButton.Frame.Size = UDim2.new(0.65, -14, 0, 50)
	fuseButton.Face.TextSize = 24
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
