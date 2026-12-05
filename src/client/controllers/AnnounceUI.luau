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
local Theme = require(script.Parent.Parent.Theme)

-- Som provisório que já vem no Roblox. Para trocar, coloque aqui o id do som novo (rbxassetid://...).
local GLOBAL_SOUND_ID = "rbxasset://sounds/electronicpingshort.wav"

local TOP_Y = 62 -- abaixo das pílulas da HUD (topo central)
local GLOBAL_SECONDS = 5 -- tempo na tela
local SERVER_SECONDS = 3
local SLIDE_SECONDS = 0.35
local HIDDEN_Y = -130 -- acima da tela (e da barra do topo), fora de vista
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

-- Protege textos vindos do servidor dentro de RichText.
local function escape(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function colored(text: string, color: Color3): string
	return `<font color="#{color:ToHex()}">{escape(text)}</font>`
end

local function buildBanner(item: Announcement): Frame
	local isGlobal = item.kind == "global"
	local rarityColor = Rarity.Color(item.rarity)
	local rarityText = Rarity.Name(item.rarity)

	local banner = Theme.Panel(gui, if isGlobal then Theme.Colors.Gold else Theme.Colors.Panel)
	banner.Name = if isGlobal then "GlobalBanner" else "ServerBanner"
	banner.AnchorPoint = Vector2.new(0.5, 1)
	banner.Position = UDim2.new(0.5, 0, 0, HIDDEN_Y) -- começa escondida acima da tela
	banner.Size = UDim2.new(0.9, 0, 0, if isGlobal then 112 else 58)

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(if isGlobal then 700 else 500, math.huge)
	sizeLimit.Parent = banner

	-- Borda pela raridade (por cima do contorno escuro padrão do painel).
	local border = banner:FindFirstChildOfClass("UIStroke")
	if border then
		border.Color = rarityColor
		border.Thickness = if isGlobal then 6 else 4
	end

	if isGlobal then
		local shine = Instance.new("UIGradient")
		shine.Color = ColorSequence.new(Theme.Colors.Gold:Lerp(Color3.new(1, 1, 1), 0.35), Theme.Colors.Gold)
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
	layout.Padding = UDim.new(0, 2)
	layout.Parent = content

	if isGlobal then
		local headline = Theme.Title(content, "🏆 Descoberta mundial! 🏆", 30, Theme.Colors.Text)
		headline.LayoutOrder = 1
		headline.Size = UDim2.new(1, 0, 0, 36)

		local message = Theme.Text(content, "", 20, Theme.Colors.Dark)
		message.LayoutOrder = 2
		message.Size = UDim2.new(1, 0, 0, 26)
		message.RichText = true
		message.Text = `{escape(item.playerName)} foi o PRIMEIRO do mundo a criar <b>{escape(item.heroName)}</b>!`

		local rarityLabel = Theme.Title(content, rarityText, 18, rarityColor)
		rarityLabel.LayoutOrder = 3
		rarityLabel.Size = UDim2.new(1, 0, 0, 22)
	else
		local message = Theme.Text(content, "", 18, Theme.Colors.Text)
		message.LayoutOrder = 1
		message.Size = UDim2.new(1, 0, 1, 0)
		message.RichText = true
		local who = colored(item.playerName, Theme.Colors.TextSecondary)
		local hero = colored(item.heroName, Theme.Colors.Gold)
		local rarityPart = colored(rarityText, rarityColor)
		message.Text = `{who} descobriu {hero} ({rarityPart}) neste servidor!`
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
