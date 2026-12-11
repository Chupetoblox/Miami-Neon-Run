--!strict
local harness = require("./harness")
local RunConfig = require("../src/shared/config/Run")
local TrackConfig = require("../src/shared/config/Track")
local CarMotion = require("../src/shared/logic/CarMotion")
local TrackLayout = require("../src/shared/logic/TrackLayout")
local TrackValidator = require("../src/shared/logic/TrackValidator")

local suite: harness.Suite = {}

local SPECS =
	{ topSpeed = 80, acceleration = 46, handling = 2.5, nitroSeconds = 2, nitroRecharge = 0.12 }

local function input(): CarMotion.Input
	return { steer = 0, brake = false, drift = false, nitro = false }
end

local function drive(state: CarMotion.State, controls: CarMotion.Input, seconds: number)
	for _ = 1, math.floor(seconds * 60) do
		CarMotion.step(state, controls, SPECS, 1, 1 / 60)
	end
end

suite["the same seed generates the same track"] = function()
	local first = TrackLayout.chunk(TrackLayout.new(42), 7)
	local second = TrackLayout.chunk(TrackLayout.new(42), 7)
	harness.equal(#first.obstacles, #second.obstacles)
	harness.near(first.obstacles[1].x, second.obstacles[1].x)
	harness.near(first.obstacles[1].d, second.obstacles[1].d)
end

suite["the start of the track is clear"] = function()
	for seed = 1, 20 do
		local layout = TrackLayout.new(seed)
		for _, obstacle in TrackLayout.chunk(layout, 0).obstacles do
			harness.truthy(obstacle.d >= TrackConfig.safeDistance)
		end
	end
end

suite["every row leaves a lane open"] = function()
	for seed = 1, 30 do
		local layout = TrackLayout.new(seed * 977)
		for index = 0, 50 do
			local rows: { [number]: number } = {}
			for _, obstacle in TrackLayout.chunk(layout, index).obstacles do
				rows[obstacle.d] = (rows[obstacle.d] or 0) + 1
			end
			for _, blocked in rows do
				harness.truthy(blocked < TrackConfig.laneCount)
			end
		end
	end
end

suite["the car speeds up on its own"] = function()
	local state = CarMotion.new()
	drive(state, input(), 4)
	harness.truthy(state.speed > CarMotion.topSpeed(SPECS) * RunConfig.cruiseStart * 0.95)
	harness.truthy(state.speed <= CarMotion.topSpeed(SPECS) + 1)
	harness.truthy(state.d > 100)
end

suite["nitro goes faster and drains"] = function()
	local state = CarMotion.new()
	local controls = input()
	drive(state, controls, 2)
	controls.nitro = true
	drive(state, controls, 1.5)
	harness.truthy(state.speed > CarMotion.cruise(SPECS, state.d) * 1.2)
	harness.truthy(state.nitro < 0.5)
end

suite["braking slows down"] = function()
	local state = CarMotion.new()
	local controls = input()
	drive(state, controls, 3)
	local before = state.speed
	controls.brake = true
	drive(state, controls, 1)
	harness.truthy(state.speed < before * 0.75)
end

suite["steering moves the car and the road edge stops it"] = function()
	local state = CarMotion.new()
	local controls = input()
	controls.steer = 1
	drive(state, controls, 3)
	harness.near(state.x, TrackConfig.halfWidth - RunConfig.carHalfWidth)
end

suite["a jump goes up and lands"] = function()
	local state = CarMotion.new()
	CarMotion.jump(state)
	local landed, top = false, 0
	for _ = 1, 120 do
		local result = CarMotion.step(state, input(), SPECS, 1, 1 / 60)
		landed = landed or result.landed
		top = math.max(top, state.y)
	end
	harness.truthy(landed)
	harness.truthy(top > 4)
end

suite["validator accepts normal driving"] = function()
	local track = TrackValidator.new(0, 0)
	for step = 1, 40 do
		local report = { x = 0, d = step * 4, airborne = false }
		harness.truthy(TrackValidator.accept(track, report, 128, step * 0.05))
	end
	harness.near(track.strikes, 0)
end

suite["validator rejects teleports and flags speed hacks"] = function()
	local track = TrackValidator.new(0, 0)
	harness.equal(
		TrackValidator.accept(track, { x = 0, d = 900, airborne = false }, 128, 0.05),
		false
	)
	harness.near(track.d, 0)
	for step = 2, 60 do
		TrackValidator.accept(track, { x = 0, d = step * 60, airborne = false }, 128, step * 0.05)
	end
	harness.truthy(TrackValidator.cheating(track))
end

suite["airborne is only believed after a ramp"] = function()
	local track = TrackValidator.new(0, 10)
	TrackValidator.accept(track, { x = 0, d = 2, airborne = true }, 128, 10.05)
	harness.equal(track.airborne, false)
end

return suite
