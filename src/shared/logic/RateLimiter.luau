--!strict
-- Token bucket por clave. El reloj se inyecta para poder testear.

export type Limit = {
	burst: number,
	perSecond: number,
}

export type RateLimiter = {
	tryConsume: (key: unknown) -> boolean,
	forget: (key: unknown) -> (),
}

type Bucket = {
	tokens: number,
	updatedAt: number,
}

local function new(limit: Limit, clock: () -> number): RateLimiter
	local buckets: { [any]: Bucket } = {}

	local function tryConsume(key: unknown): boolean
		local now = clock()
		local bucket = buckets[key :: any]
		if not bucket then
			bucket = { tokens = limit.burst, updatedAt = now }
			buckets[key :: any] = bucket
		end
		local refill = (now - bucket.updatedAt) * limit.perSecond
		bucket.tokens = math.min(limit.burst, bucket.tokens + refill)
		bucket.updatedAt = now
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	local function forget(key: unknown)
		buckets[key :: any] = nil
	end

	return { tryConsume = tryConsume, forget = forget }
end

return { new = new }
