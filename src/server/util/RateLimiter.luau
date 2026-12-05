--!strict
-- Limita quantos pedidos cada jogador pode fazer por segundo (anti-trapaça / auto-clicker).
--
--   local limiter = RateLimiter.new(10)        -- 10 pedidos por segundo
--   if not limiter:Allow(player) then return end

local Players = game:GetService("Players")

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: { perSecond: number, windows: { [Player]: { start: number, count: number } } },
	RateLimiter
))

function RateLimiter.new(perSecond: number): RateLimiter
	local self = setmetatable({ perSecond = perSecond, windows = {} }, RateLimiter)
	Players.PlayerRemoving:Connect(function(player)
		self.windows[player] = nil
	end)
	return self
end

-- true se o pedido pode ser atendido agora.
function RateLimiter.Allow(self: RateLimiter, player: Player): boolean
	local now = os.clock()
	local window = self.windows[player]
	if window == nil or now - window.start >= 1 then
		self.windows[player] = { start = now, count = 1 }
		return true
	end
	if window.count >= self.perSecond then
		return false
	end
	window.count += 1
	return true
end

return RateLimiter
