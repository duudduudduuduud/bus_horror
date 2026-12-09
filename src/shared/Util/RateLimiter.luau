--!strict
-- Token-bucket rate limiter keyed by numeric key (UserId) for cross-runtime Lune & Server testing.

export type RateLimiter = {
	allow: (self: RateLimiter, key: number) -> boolean,
	clear: (self: RateLimiter, key: number) -> (),
	clearAll: (self: RateLimiter) -> (),
	getKeyCount: (self: RateLimiter) -> number,
}

type Bucket = {
	tokens: number,
	last: number,
}

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(capacity: number, windowSeconds: number, clockFn: (() -> number)?): RateLimiter
	assert(capacity > 0, "RateLimiter capacity must be > 0")
	assert(windowSeconds > 0, "RateLimiter windowSeconds must be > 0")

	local nowFn = clockFn or os.clock
	local refillRate = capacity / windowSeconds
	local buckets: { [number]: Bucket } = {}

	local self = {}

	function self.allow(_self: RateLimiter, key: number): boolean
		local now = nowFn()
		local bucket = buckets[key]
		if bucket == nil then
			bucket = {
				tokens = capacity,
				last = now,
			}
			buckets[key] = bucket
		else
			local elapsed = math.max(0, now - bucket.last)
			bucket.tokens = math.min(capacity, bucket.tokens + elapsed * refillRate)
			bucket.last = now
		end

		if bucket.tokens >= 1 then
			bucket.tokens -= 1
			return true
		end
		return false
	end

	function self.clear(_self: RateLimiter, key: number)
		buckets[key] = nil
	end

	function self.clearAll(_self: RateLimiter)
		table.clear(buckets)
	end

	function self.getKeyCount(_self: RateLimiter): number
		local count = 0
		for _ in buckets do
			count += 1
		end
		return count
	end

	return self :: any
end

return RateLimiter
