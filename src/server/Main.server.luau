--!strict
-- Inicia todos os serviços do servidor: primeiro Init de todos, depois Start de todos.
-- Para adicionar um serviço novo, crie o arquivo em services/ e coloque o nome na lista abaixo.

local servicesFolder = script.Parent:WaitForChild("services")

local ORDER = {
	"DataService",
	"EconomyService",
	"FusionService",
	"LeaderboardService",
	"DiscoveryService",
	"ProgressionService",
	"InvasionService",
	"MonetizationService",
	"RetentionService",
}

local services = {}

for _, name in ORDER do
	services[name] = require(servicesFolder:WaitForChild(name) :: ModuleScript) :: any
end

for _, name in ORDER do
	services[name].Init()
end

for _, name in ORDER do
	task.spawn(services[name].Start)
end

print("[Servidor] Fábrica de Heróis iniciada")
