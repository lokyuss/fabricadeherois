--!strict
-- Faixas de descoberta, a partir do Remote Discovery. Fase 2.
--   global: faixa dourada grande ("Fulano foi o PRIMEIRO do mundo a criar Tempestade Negra!")
--   server: faixa menor ("Fulano descobriu Vapor neste servidor!")
-- Vários anúncios entram numa fila e aparecem um de cada vez. A borda tem a cor da raridade.

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local HeroInfo = require(script.Parent.Parent.HeroInfo)
local Rarity = require(script.Parent.Parent.Rarity)
local ServerApi = require(script.Parent.Parent.ServerApi)

-- Som provisório que já vem no Roblox. Para trocar, coloque aqui o id do som novo (rbxassetid://...).
local GLOBAL_SOUND_ID = "rbxasset://sounds/electronicpingshort.wav"

local TOP_Y = 58 -- abaixo dos contadores da HUD (topo central)
local GLOBAL_SECONDS = 5 -- tempo na tela
local SERVER_SECONDS = 3
local SLIDE_SECONDS = 0.35
local HIDDEN_Y = -100 -- acima da tela (e da barra do topo), fora de vista
local MAX_QUEUE = 10 -- se acumular mais que isso, os anúncios do servidor mais antigos são descartados

type Announcement = {
	kind: string,
	heroId: string,
	heroName: string,
	rarity: string?,
	playerName: string,
}

local AnnounceUI = {}

local gui: ScreenGui
local globalSound: Sound
local queue: { Announcement } = {}
local wakeUp: thread? = nil

local function makeLabel(parent: Instance, text: string, size: number, color: Color3, font: Enum.Font): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, size + 6)
	label.Font = font
	label.TextSize = size
	label.TextWrapped = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = parent

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = label
	return label
end

local function buildBanner(item: Announcement): Frame
	local isGlobal = item.kind == "global"
	local rarityColor = Rarity.Color(item.rarity)

	local banner = Instance.new("Frame")
	banner.Name = if isGlobal then "GlobalBanner" else "ServerBanner"
	banner.AnchorPoint = Vector2.new(0.5, 1)
	banner.Position = UDim2.new(0.5, 0, 0, HIDDEN_Y) -- começa escondida acima da tela
	banner.Size = UDim2.new(0.9, 0, 0, if isGlobal then 96 else 54)
	banner.BackgroundColor3 = if isGlobal then Color3.fromRGB(255, 200, 50) else Color3.fromRGB(30, 30, 40)
	banner.BackgroundTransparency = if isGlobal then 0 else 0.15
	banner.Parent = gui

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(if isGlobal then 680 else 480, math.huge)
	sizeLimit.Parent = banner

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = banner

	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Thickness = if isGlobal then 5 else 3
	border.Color = rarityColor
	border.Parent = banner

	if isGlobal then
		local shine = Instance.new("UIGradient")
		shine.Color = ColorSequence.new(Color3.fromRGB(255, 235, 140), Color3.fromRGB(230, 150, 20))
		shine.Rotation = 90
		shine.Parent = banner
	end

	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Size = UDim2.new(1, -24, 1, -12)
	content.Position = UDim2.fromOffset(12, 6)
	content.Parent = banner

	local layout = Instance.new("UIListLayout")
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = content

	local rarityText = Rarity.Name(item.rarity)
	if isGlobal then
		makeLabel(content, "🏆 DESCOBERTA MUNDIAL 🏆", 16, Color3.fromRGB(120, 60, 0), Enum.Font.GothamBlack).LayoutOrder = 1
		makeLabel(
			content,
			`{item.playerName} foi o PRIMEIRO do mundo a criar {item.heroName}!`,
			24,
			Color3.new(1, 1, 1),
			Enum.Font.GothamBlack
		).LayoutOrder = 2
		makeLabel(content, rarityText, 16, rarityColor, Enum.Font.GothamBold).LayoutOrder = 3
	else
		makeLabel(
			content,
			`{item.playerName} descobriu {item.heroName} ({rarityText}) neste servidor!`,
			18,
			Color3.fromRGB(255, 215, 90),
			Enum.Font.GothamBold
		).LayoutOrder = 1
	end

	return banner
end

local function show(item: Announcement)
	local banner = buildBanner(item)
	local height = banner.Size.Y.Offset
	local inInfo = TweenInfo.new(SLIDE_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local outInfo = TweenInfo.new(SLIDE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

	if item.kind == "global" then
		globalSound:Play()
	end

	local slideIn = TweenService:Create(banner, inInfo, { Position = UDim2.new(0.5, 0, 0, TOP_Y + height) })
	slideIn:Play()
	slideIn.Completed:Wait()

	task.wait(if item.kind == "global" then GLOBAL_SECONDS else SERVER_SECONDS)

	local slideOut = TweenService:Create(banner, outInfo, { Position = UDim2.new(0.5, 0, 0, HIDDEN_Y) })
	slideOut:Play()
	slideOut.Completed:Wait()
	banner:Destroy()
end

local function enqueue(item: Announcement)
	if #queue >= MAX_QUEUE then
		-- Fila cheia: descarta o anúncio de servidor mais antigo (os globais são mais importantes).
		for index, queued in queue do
			if queued.kind ~= "global" then
				table.remove(queue, index)
				break
			end
		end
		if #queue >= MAX_QUEUE then
			table.remove(queue, 1)
		end
	end
	table.insert(queue, item)

	local sleeping = wakeUp
	if sleeping then
		wakeUp = nil
		task.spawn(sleeping)
	end
end

-- Confere o formato do contrato antes de mostrar.
local function onDiscovery(payload: any)
	local kind = payload.kind
	if (kind ~= "global" and kind ~= "server") or type(payload.heroName) ~= "string" then
		return
	end
	if type(payload.heroId) == "string" then
		HeroInfo.Remember(payload.heroId, payload.heroName, payload.rarity)
	end
	enqueue({
		kind = kind,
		heroId = if type(payload.heroId) == "string" then payload.heroId else "",
		heroName = payload.heroName,
		rarity = if type(payload.rarity) == "string" then payload.rarity else nil,
		playerName = if type(payload.playerName) == "string" then payload.playerName else "Alguém",
	})
end

function AnnounceUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "Announce"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10 -- por cima das outras telas
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	globalSound = Instance.new("Sound")
	globalSound.Name = "DiscoveryGlobal"
	globalSound.SoundId = GLOBAL_SOUND_ID
	globalSound.Volume = 0.8
	globalSound.PlaybackSpeed = 0.8
	globalSound.Parent = SoundService
end

function AnnounceUI.Start()
	ServerApi.OnDiscovery(onDiscovery)

	-- Mostra a fila, um anúncio de cada vez.
	while true do
		local item = table.remove(queue, 1)
		if item then
			show(item)
		else
			wakeUp = coroutine.running()
			coroutine.yield()
		end
	end
end

return AnnounceUI
