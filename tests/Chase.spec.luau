--!strict
local harness = require("./harness")
local RunConfig = require("../src/shared/config/Run")
local CarMotion = require("../src/shared/logic/CarMotion")
local Economy = require("../src/shared/logic/Economy")
local Perks = require("../src/shared/logic/Perks")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local RunSim = require("../src/shared/logic/RunSim")
local TrackLayout = require("../src/shared/logic/TrackLayout")

local suite: harness.Suite = {}

local function newRun(): RunSim.Run
	local stats = Economy.stats(ProfileSchema.default(), "sunny", Perks.none)
	return RunSim.new(5, stats, 1, 0)
end

-- Avanza en línea recta a la velocidad de crucero.
local function cruise(run: RunSim.Run, seconds: number)
	local now = 0
	local d = 0
	while now < seconds and run.status == "running" do
		now += 0.05
		d += CarMotion.cruise(run.stats, d) * 0.05
		RunSim.report(run, { x = CarMotion.new().x, d = d, airborne = false }, now)
		RunSim.step(run, 0.05, now)
	end
end

local function emptyTrack(run: RunSim.Run)
	for index = 0, 60 do
		run.layout.chunks[index] = { index = index, obstacles = {}, pickups = {}, ramps = {} }
	end
end

suite["one more cop every second"] = function()
	local run = newRun()
	emptyTrack(run)
	cruise(run, 20.01)
	harness.equal(run.cops, RunConfig.initialCops + 20)
end

suite["driving clean keeps the cops away"] = function()
	local run = newRun()
	emptyTrack(run)
	cruise(run, 30)
	harness.equal(run.status, "running")
	harness.truthy(run.gap > RunConfig.gapMax * 0.9)
end

suite["a stopped car ends up busted"] = function()
	local run = newRun()
	local now = 0
	while run.status == "running" and now < 60 do
		now += 0.1
		RunSim.report(run, { x = 0, d = 0, airborne = false }, now)
		RunSim.step(run, 0.1, now)
	end
	harness.equal(run.status, "down")
	harness.equal(run.reason, "busted")
end

suite["never dodging ends the run"] = function()
	local run = newRun()
	cruise(run, 240)
	harness.equal(run.status, "down")
	harness.truthy(run.health < run.stats.armor)
end

suite["hitting an obstacle costs armor and lets the cops close in"] = function()
	local run = newRun()
	emptyTrack(run)
	table.insert(run.layout.chunks[2].obstacles, {
		id = 1,
		kind = "traffic",
		x = CarMotion.new().x,
		d = 500,
		halfWidth = 3.4,
		halfLength = 6,
	})
	cruise(run, 12)
	harness.truthy(run.health < run.stats.armor)
	harness.truthy(run.gap < RunConfig.gapMax)
end

suite["squeezing past an obstacle is a near miss"] = function()
	local run = newRun()
	emptyTrack(run)
	table.insert(run.layout.chunks[2].obstacles, {
		id = 1,
		kind = "traffic",
		x = CarMotion.new().x + 3.4 + RunConfig.carHalfWidth + 1,
		d = 500,
		halfWidth = 3.4,
		halfLength = 6,
	})
	cruise(run, 12)
	harness.equal(run.nearMisses, 1)
	harness.equal(run.health, run.stats.armor)
end

suite["pickups pay only once"] = function()
	local run = newRun()
	emptyTrack(run)
	table.insert(
		run.layout.chunks[0].pickups,
		{ id = 1, kind = "case", value = 1000, x = CarMotion.new().x, d = 100 }
	)
	cruise(run, 5)
	harness.truthy(run.taken[1])
	harness.truthy(run.cash > 1000)
	harness.truthy(run.cash < 2000)
end

local function wall(run: RunSim.Run, d: number)
	table.insert(run.layout.chunks[d // 240].obstacles, {
		id = d,
		kind = "traffic",
		x = CarMotion.new().x,
		d = d,
		halfWidth = 3.4,
		halfLength = 6,
	})
end

local function powerUp(run: RunSim.Run, kind: string, d: number)
	table.insert(
		run.layout.chunks[d // 240].pickups,
		{ id = d + 1, kind = kind, value = 0, x = CarMotion.new().x, d = d }
	)
end

suite["ghost mode goes through obstacles"] = function()
	local run = newRun()
	emptyTrack(run)
	powerUp(run, "ghost", 400)
	wall(run, 600)
	cruise(run, 9)
	harness.truthy(run.taken[401])
	harness.equal(run.health, run.stats.armor)
end

suite["power ups wear off"] = function()
	local run = newRun()
	emptyTrack(run)
	powerUp(run, "ghost", 300)
	wall(run, 2000)
	cruise(run, 30)
	harness.truthy(run.health < run.stats.armor)
end

suite["the track hands out every power up"] = function()
	local seen: { [string]: boolean } = {}
	local layout = TrackLayout.new(11)
	for index = 0, 80 do
		for _, pickup in TrackLayout.chunk(layout, index).pickups do
			seen[pickup.kind] = true
		end
	end
	harness.truthy(seen.turbo and seen.ghost and seen.magnet)
end

suite["surviving earns cash"] = function()
	local run = newRun()
	for step = 1, 20 do
		RunSim.step(run, 0.1, step * 0.1)
	end
	harness.truthy(run.cash > 0)
end

suite["continue works only once per run"] = function()
	local run = newRun()
	run.status = "down"
	run.health = 0
	run.gap = 0
	harness.truthy(RunSim.revive(run, 10))
	harness.equal(run.health, run.stats.armor)
	harness.equal(run.gap, RunConfig.gapMax)
	run.status = "down"
	harness.equal(RunSim.revive(run, 20), false)
end

suite["combo multiplier is capped"] = function()
	harness.near(RunSim.comboMultiplier(0), 1)
	harness.near(RunSim.comboMultiplier(1000), RunConfig.comboMax)
end

suite["the layout object is reused between lookups"] = function()
	local layout = TrackLayout.new(9)
	harness.equal(TrackLayout.chunk(layout, 3), TrackLayout.chunk(layout, 3))
end

return suite
