--!strict
-- Invasão de vilão. Fase 3.
-- A cada Config.InvasionInterval, avisa com Config.InvasionWarning de antecedência,
-- cria o chefão com vida proporcional aos jogadores e reparte a recompensa pelo dano.

local InvasionService = {}

local active = false

-- true enquanto uma invasão está acontecendo (usado pelas fusões secretas).
function InvasionService.IsActive(): boolean
	return active
end

function InvasionService.Init()
	-- TODO
end

function InvasionService.Start()
	-- TODO: ligar/desligar `active` no ciclo da invasão
end

return InvasionService
