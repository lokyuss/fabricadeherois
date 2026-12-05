--!strict
-- Chaves de desenvolvimento do cliente.

local RunService = game:GetService("RunService")

local DevFlags = {}

-- true: o cliente usa o FakeServer (servidor de mentira, só para testar as telas).
-- Quando o EconomyService do Davyd estiver pronto, mude para false.
DevFlags.UseFakeServer = false

-- Segurança: fora do Studio o servidor falso nunca liga, mesmo que alguém esqueça a chave em true.
DevFlags.FakeServerActive = DevFlags.UseFakeServer and RunService:IsStudio()

if DevFlags.UseFakeServer and not DevFlags.FakeServerActive then
	warn("[DevFlags] UseFakeServer está true, mas fora do Studio o servidor falso fica desligado.")
end

return DevFlags
