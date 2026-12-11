--!strict
local harness = require("./harness")
local Zones = require("../src/shared/config/Zones")
local CarMotion = require("../src/shared/logic/CarMotion")
local CityLayout = require("../src/shared/logic/CityLayout")
local TrackValidator = require("../src/shared/logic/TrackValidator")

local suite: harness.Suite = {}

local SPECS =
	{ topSpeed = 80, acceleration = 46, handling = 2.5, nitroSeconds = 2, nitroRecharge = 0.12 }

local function input(): CarMotion.Input
	return { throttle = 1, steer = 0, brake = false, drift = false, nitro = false }
end

local function drive(
	state: CarMotion.State,
	controls: CarMotion.Input,
	seconds: number,
	layout: CityLayout.Layout
)
	for _ = 1, math.floor(seconds * 60) do
		CarMotion.step(state, controls, SPECS, 1, layout, 1 / 60)
	end
end

local function emptyLayout(): CityLayout.Layout
	local layout = CityLayout.generate("beach")
	table.clear(layout.ramps)
	return layout
end

suite["every zone generates the same layout twice"] = function()
	for _, zone in Zones.list do
		local first = CityLayout.generate(zone.id)
		local second = CityLayout.generate(zone.id)
		harness.equal(#first.blocks, first.cellsX * first.cellsZ)
		harness.equal(#first.ramps, zone.ramps)
		harness.near(first.ramps[#first.ramps].x, second.ramps[#second.ramps].x)
	end
end

suite["spawn point is on a free road"] = function()
	for _, zone in Zones.list do
		local layout = CityLayout.generate(zone.id)
		local x, z = CityLayout.spawnPoint(layout)
		local px, pz = CityLayout.collide(layout, x, z, 4)
		harness.near(px, x)
		harness.near(pz, z)
	end
end

suite["throttle reaches but does not exceed top speed"] = function()
	local layout = emptyLayout()
	local x, z, heading = CityLayout.spawnPoint(layout)
	local state = CarMotion.new(x, z, heading)
	drive(state, input(), 4, layout)
	harness.truthy(CarMotion.speed(state) > 70)
	harness.truthy(CarMotion.speed(state) <= SPECS.topSpeed + 1)
	harness.truthy(state.z < z)
end

suite["nitro goes faster and drains"] = function()
	local layout = emptyLayout()
	local state = CarMotion.new(0, 40, 0)
	local controls = input()
	drive(state, controls, 2, layout)
	controls.nitro = true
	drive(state, controls, 1.5, layout)
	harness.truthy(CarMotion.speed(state) > SPECS.topSpeed)
	harness.truthy(state.nitro < 0.5)
end

suite["steering right turns the car right"] = function()
	local layout = emptyLayout()
	local state = CarMotion.new(0, 40, 0)
	drive(state, input(), 1, layout)
	local controls = input()
	controls.steer = 1
	drive(state, controls, 0.2, layout)
	harness.truthy(state.vx > 0)
end

suite["ramps make the car jump and land"] = function()
	local layout = emptyLayout()
	table.insert(layout.ramps, { x = 0, z = -60, heading = 0 })
	local state = CarMotion.new(0, 40, 0)
	local jumped, landed = false, false
	for _ = 1, 360 do
		local result = CarMotion.step(state, input(), SPECS, 1, layout, 1 / 60)
		jumped = jumped or result.jumped
		landed = landed or result.landed
	end
	harness.truthy(jumped)
	harness.truthy(landed)
end

suite["buildings stop the car"] = function()
	local layout = emptyLayout()
	for _, block in layout.blocks do
		block.open = false
	end
	local state = CarMotion.new(0, 80, -math.pi / 2)
	drive(state, input(), 3, layout)
	harness.truthy(state.x < layout.roadWidth / 2)
end

suite["validator accepts normal driving"] = function()
	local layout = emptyLayout()
	local track = TrackValidator.new(0, 40, 0, 0)
	for step = 1, 40 do
		local report = { x = 0, z = 40 - step * 4, heading = 0, airborne = false }
		harness.truthy(TrackValidator.accept(track, report, 128, layout, step * 0.05))
	end
	harness.near(track.strikes, 0)
end

suite["validator rejects teleports and flags speed hacks"] = function()
	local layout = emptyLayout()
	local track = TrackValidator.new(0, 40, 0, 0)
	local jump = { x = 0, z = -500, heading = 0, airborne = false }
	harness.equal(TrackValidator.accept(track, jump, 128, layout, 0.05), false)
	harness.near(track.z, 40)
	for step = 2, 60 do
		jump.z = 40 - step * 40
		TrackValidator.accept(track, jump, 128, layout, step * 0.05)
	end
	harness.truthy(TrackValidator.cheating(track))
end

suite["airborne is only believed near a ramp"] = function()
	local layout = emptyLayout()
	local track = TrackValidator.new(0, 40, 0, 10)
	TrackValidator.accept(
		track,
		{ x = 0, z = 38, heading = 0, airborne = true },
		128,
		layout,
		10.05
	)
	harness.equal(track.airborne, false)
end

return suite
