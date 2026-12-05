--!strict
-- Contrato entre servidor e cliente. Todos os RemoteEvents do jogo têm o nome definido aqui.
-- Só mude um nome depois de combinar com o outro, porque os dois lados dependem dele.
--
-- No servidor, Remotes.Get cria o RemoteEvent se ele ainda não existir.
-- No cliente, Remotes.Get espera o servidor criar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Names = {
	Train = "Train", -- cliente -> servidor: jogador clicou para treinar
	BuyPower = "BuyPower", -- cliente -> servidor: comprar um poder base (id do poder)
	Fuse = "Fuse", -- cliente -> servidor: fundir uma lista de ids de poderes/heróis
	FuseResult = "FuseResult", -- servidor -> cliente: resultado da fusão (herói criado ou "nada aconteceu")
	EquipHero = "EquipHero", -- cliente -> servidor: equipar ou desequipar um herói
	Rebirth = "Rebirth", -- cliente -> servidor: fazer rebirth (sem dados)
	UnlockZone = "UnlockZone", -- cliente -> servidor: abrir o portão da próxima zona (zone: number)
	DataChanged = "DataChanged", -- servidor -> cliente: os dados do jogador mudaram
	Discovery = "Discovery", -- servidor -> todos: anúncio de descoberta (global ou do servidor)
	InvasionState = "InvasionState", -- servidor -> todos: aviso, início, vida e fim da invasão
	AttackBoss = "AttackBoss", -- cliente -> servidor: atacar o chefão (sem dados)
	Leaderboards = "Leaderboards", -- servidor -> clientes: mural dos descobridores e rankings
	UseGems = "UseGems", -- cliente -> servidor: gastar Gemas na loja ("Dica" ou "Boost")
	ChooseSide = "ChooseSide", -- cliente -> servidor: escolher ou trocar de lado ("Heroi" ou "Vilao")
	ClaimDaily = "ClaimDaily", -- cliente -> servidor: resgatar a recompensa diária (sem dados)
	ClaimQuest = "ClaimQuest", -- cliente -> servidor: resgatar missão concluída (index: number)
	Rewards = "Rewards", -- servidor -> cliente: recompensa recebida (offline, diária ou missão)
	ShopResult = "ShopResult", -- servidor -> cliente: resultado de compra com Gemas ou Robux
}

local FOLDER_NAME = "Remotes"

local function getFolder(): Instance
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if folder == nil then
			local newFolder = Instance.new("Folder")
			newFolder.Name = FOLDER_NAME
			newFolder.Parent = ReplicatedStorage
			return newFolder
		end
		return folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function Remotes.Get(name: string): RemoteEvent
	local folder = getFolder()
	local existing = folder:FindFirstChild(name)
	if existing then
		return existing :: RemoteEvent
	end
	if RunService:IsServer() then
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
