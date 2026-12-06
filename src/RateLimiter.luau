-- Token bucket per key (usually a Player). One limiter per remote.
local RateLimiter = {}
RateLimiter.__index = RateLimiter

type Bucket = { tokens: number, at: number }

export type RateLimiter = typeof(setmetatable(
	{} :: { perSecond: number, burst: number, clock: () -> number, buckets: { [any]: Bucket } },
	RateLimiter
))

-- `burst` defaults to `perSecond`. `clock` is injectable for tests.
function RateLimiter.new(perSecond: number, burst: number?, clock: (() -> number)?): RateLimiter
	assert(perSecond > 0, "perSecond must be positive")
	return setmetatable({
		perSecond = perSecond,
		burst = burst or perSecond,
		clock = clock or os.clock,
		buckets = {},
	}, RateLimiter)
end

function RateLimiter.allow(self: RateLimiter, key: any): boolean
	local now = self.clock()
	local bucket = self.buckets[key]
	if not bucket then
		bucket = { tokens = self.burst, at = now }
		self.buckets[key] = bucket
	end
	bucket.tokens = math.min(self.burst, bucket.tokens + (now - bucket.at) * self.perSecond)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

-- Call from Players.PlayerRemoving, or the table grows for the server's lifetime.
function RateLimiter.forget(self: RateLimiter, key: any)
	self.buckets[key] = nil
end

return RateLimiter
