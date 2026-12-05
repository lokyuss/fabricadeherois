--!strict
-- Inicia os controllers do cliente: primeiro Init de todos, depois Start de todos.

local controllersFolder = script.Parent:WaitForChild("controllers")

local ORDER = {
	"HudController",
	"TrainController",
	"ShopController",
	"FusionUI",
	"NotebookUI",
	"AnnounceUI",
	"AmbientFx",
}

local controllers = {}

for _, name in ORDER do
	controllers[name] = require(controllersFolder:WaitForChild(name) :: ModuleScript) :: any
end

for _, name in ORDER do
	controllers[name].Init()
end

for _, name in ORDER do
	task.spawn(controllers[name].Start)
end
