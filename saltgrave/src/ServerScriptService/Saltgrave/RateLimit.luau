--!strict
-- Token buckets, one per name.
local RateLimit = {}

export type Bucket = { tokens: number, at: number }
export type Limiter = { [string]: Bucket }

function RateLimit.new(): Limiter
	return {}
end

function RateLimit.allow(limiter: Limiter, name: string, now: number, perSecond: number, burst: number): boolean
	local b = limiter[name]
	if not b then
		b = { tokens = burst, at = now }
		limiter[name] = b
	end
	b.tokens = math.min(burst, b.tokens + math.max(0, now - b.at) * perSecond)
	b.at = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

return RateLimit
