--!strict
-- Salva e carrega o perfil de cada jogador.
-- Fase 1. Use ProfileStore (ou similar) para evitar perda e duplicação de dados.
--
-- Perfil: Energia, Gemas, Fragmentos, poderes, heróis, heróis equipados,
-- rebirths, lado (Herói/Vilão), descobertas e títulos.

local DataService = {}

function DataService.Init()
	-- TODO: preparar o ProfileStore
end

function DataService.Start()
	-- TODO: carregar o perfil em PlayerAdded e salvar em PlayerRemoving / BindToClose
end

return DataService
