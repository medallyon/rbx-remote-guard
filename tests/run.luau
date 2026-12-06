-- Plain Luau, no Roblox needed: `luau tests/run.luau` or `lune run tests/run.luau`.
local Guard = require("../src/Guard")
local RateLimiter = require("../src/RateLimiter")
local StepMachine = require("../src/StepMachine")
local Grants = require("../src/Grants")

local failures = 0
local function test(name: string, body: () -> ())
	local ok, err = pcall(body)
	if not ok then
		failures += 1
		print(`FAIL {name}: {err}`)
	end
end

local function fakeClock()
	local t = 0
	return function()
		return t
	end, function(seconds: number)
		t += seconds
	end
end

test("Guard.number rejects NaN, infinity, wrong type and out of range", function()
	assert(Guard.number(5, 0, 10))
	assert(not Guard.number(0 / 0, 0, 10))
	assert(not Guard.number(math.huge, 0, 10))
	assert(not Guard.number(-math.huge, 0, 10))
	assert(not Guard.number("5", 0, 10))
	assert(not Guard.number(11, 0, 10))
end)

test("Guard.integer rejects fractions", function()
	assert(Guard.integer(3, 0, 10))
	assert(not Guard.integer(3.5, 0, 10))
	assert(not Guard.integer(0 / 0, 0, 10))
end)

test("Guard.string and Guard.oneOf", function()
	assert(Guard.string("arena", 16))
	assert(not Guard.string(string.rep("x", 17), 16))
	assert(not Guard.string(nil, 16))
	local rooms = { arena = true, lobby = true }
	assert(Guard.oneOf("arena", rooms))
	assert(not Guard.oneOf("__index", rooms))
	assert(not Guard.oneOf(1, rooms))
end)

test("Guard.array accepts short sequences only", function()
	assert(Guard.array({}, 3))
	assert(Guard.array({ 1, 2, 3 }, 3))
	assert(not Guard.array({ 1, 2, 3, 4 }, 3))
	assert(not Guard.array({ a = 1 }, 3))
	assert(not Guard.array({ [1] = 1, [3] = 3 }, 3))
	assert(not Guard.array("123", 3))
end)

test("RateLimiter allows a burst, then refills over time", function()
	local clock, advance = fakeClock()
	local limiter = RateLimiter.new(2, 2, clock)
	assert(limiter:allow("p"))
	assert(limiter:allow("p"))
	assert(not limiter:allow("p"))
	assert(limiter:allow("other"), "keys are independent")
	advance(0.5)
	assert(limiter:allow("p"))
	assert(not limiter:allow("p"))
	advance(10)
	assert(limiter:allow("p"))
	assert(limiter:allow("p"))
	assert(not limiter:allow("p"), "refill is capped at burst")
end)

test("RateLimiter.forget resets a key", function()
	local clock = fakeClock()
	local limiter = RateLimiter.new(1, 1, clock)
	assert(limiter:allow("p"))
	assert(not limiter:allow("p"))
	limiter:forget("p")
	assert(limiter:allow("p"))
end)

local STEPS = {
	{ id = "learn", minSeconds = 20 },
	{ id = "clear", minSeconds = 45 },
}

test("StepMachine flags unstarted, out-of-order and too-fast steps", function()
	local clock, advance = fakeClock()
	local flags = {}
	local quest = StepMachine.new(STEPS, {
		clock = clock,
		onFlag = function(_, reason)
			table.insert(flags, reason)
		end,
	})
	assert(not quest:advance("p", "learn"))
	quest:start("p")
	assert(not quest:advance("p", "clear"))
	advance(5)
	assert(not quest:advance("p", "learn"))
	assert(table.concat(flags, ",") == "not_started,out_of_order,too_fast", table.concat(flags, ","))
	assert(quest:currentStep("p") == "learn")
end)

test("StepMachine completes once, in order", function()
	local clock, advance = fakeClock()
	local completed = 0
	local quest = StepMachine.new(STEPS, {
		clock = clock,
		onComplete = function()
			completed += 1
		end,
	})
	quest:start("p")
	advance(20)
	assert(quest:advance("p", "learn"))
	advance(44)
	assert(not quest:advance("p", "clear"), "timer restarts per step")
	advance(1)
	assert(quest:advance("p", "clear"))
	assert(quest:isComplete("p"))
	assert(quest:currentStep("p") == nil)
	assert(not quest:advance("p", "clear"))
	assert(completed == 1)
end)

test("Grants.grant pays out once per id", function()
	local grants = {}
	local coins = 0
	local function pay()
		coins += 100
	end
	assert(Grants.grant(grants, "quest_complete", pay, 1))
	assert(not Grants.grant(grants, "quest_complete", pay, 2))
	assert(Grants.grant(grants, "partner_a_claim", pay, 3))
	assert(coins == 200)
	assert(Grants.has(grants, "quest_complete"))
	assert(grants.quest_complete == 1)
end)

test("Grants.grant records the id even if apply errors", function()
	local grants = {}
	pcall(Grants.grant, grants, "g", function()
		error("boom")
	end)
	assert(Grants.has(grants, "g"))
end)

if failures > 0 then
	error(`{failures} test(s) failed`)
end
print("all tests passed")
