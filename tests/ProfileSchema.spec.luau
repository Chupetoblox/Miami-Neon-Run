--!strict
local harness = require("./harness")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")

local suite: harness.Suite = {}

suite["empty data migrates to a playable profile"] = function()
	local data = assert(ProfileSchema.load({}))
	harness.equal(data.version, ProfileSchema.currentVersion)
	harness.equal(data.equippedCar, "sunny")
	harness.truthy(data.zones.beach)
end

suite["newer data is refused instead of overwritten"] = function()
	local data, problem = ProfileSchema.load({ version = ProfileSchema.currentVersion + 1 })
	harness.equal(data, nil)
	harness.truthy(problem)
end

suite["migration does not touch the original table"] = function()
	local raw = { cash = 10 }
	ProfileSchema.load(raw)
	harness.equal((raw :: any).version, nil)
end

suite["a failing step reports the problem"] = function()
	local data, problem = ProfileSchema.migrate({}, {
		function()
			error("boom")
		end,
	}, 1)
	harness.equal(data, nil)
	harness.truthy(problem)
end

suite["corrupt values are sanitized"] = function()
	local data = assert(ProfileSchema.load({
		version = 1,
		cash = -50,
		rebirths = 0 / 0,
		equippedCar = "phantom",
		selectedZone = "port",
		cars = { sunny = { upgrades = { speed = 2.9 } } },
		zones = {},
		receipts = { "a", 3, "b" },
	}))
	harness.equal(data.cash, 0)
	harness.equal(data.rebirths, 0)
	harness.equal(data.equippedCar, "sunny")
	harness.equal(data.selectedZone, "beach")
	harness.equal(data.cars.sunny.upgrades.speed, 2)
	harness.equal(#data.receipts, 2)
end

return suite
