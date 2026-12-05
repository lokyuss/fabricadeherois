--!strict
-- Registro global de descobertas e anúncios. Fase 2. O coração do jogo.
-- - DataStore "Descobertas": uma chave por herói (ex.: "heroi_TempestadeNegra").
-- - Gravar com UpdateAsync, que só grava se ainda estiver vazio (evita dois ganhadores).
-- - Primeira do mundo: MessagingService avisa todos os servidores; título + aura dourada.
-- - Primeira do servidor: anúncio menor, só neste servidor.
-- - Mural dos Descobridores: últimos Config.WallSize + ranking (OrderedDataStore).

local DiscoveryService = {}

function DiscoveryService.Init()
	-- TODO
end

function DiscoveryService.Start()
	-- TODO: inscrever no tópico do MessagingService e repassar pelo Remote Discovery
end

return DiscoveryService
