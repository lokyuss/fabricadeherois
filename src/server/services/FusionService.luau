--!strict
-- Valida e executa fusões. Fase 2.
-- 1. Confere se o jogador tem os ingredientes e a Energia da taxa.
-- 2. Procura a receita em ServerStorage.ServerData.Fusions (Fusions.KeyFor).
-- 3. Inválida: devolve Config.FailedFusionRefund dos ingredientes.
-- 4. Válida: gasta ingredientes + taxa, dá o herói e chama o DiscoveryService.

local FusionService = {}

function FusionService.Init()
	-- TODO
end

function FusionService.Start()
	-- TODO: ouvir o Remote Fuse
end

return FusionService
