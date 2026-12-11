--!strict
local harness = require("./harness")
local Guard = require("../src/shared/logic/Guard")
local RateLimiter = require("../src/shared/logic/RateLimiter")
local Format = require("../src/shared/util/Format")

local suite: harness.Suite = {}

suite["rate limiter allows a burst and refills"] = function()
	local now = 0
	local limiter = RateLimiter.new({ burst = 2, perSecond = 1 }, function()
		return now
	end)
	harness.truthy(limiter.tryConsume("a"))
	harness.truthy(limiter.tryConsume("a"))
	harness.equal(limiter.tryConsume("a"), false)
	now = 1
	harness.truthy(limiter.tryConsume("a"))
end

suite["guards reject bad input"] = function()
	harness.equal(Guard.integer(0 / 0, 0, 10), nil)
	harness.equal(Guard.integer(1.5, 0, 10), nil)
	harness.equal(Guard.integer(11, 0, 10), nil)
	harness.equal(Guard.shortString(string.rep("a", 50), 10), nil)
	harness.equal(Guard.shortString("ok", 10), "ok")
end

suite["numbers are shortened for the UI"] = function()
	harness.equal(Format.short(950), "950")
	harness.equal(Format.short(12500), "12.5K")
	harness.equal(Format.short(2000000), "2M")
	harness.equal(Format.clock(75), "1:15")
end

return suite
