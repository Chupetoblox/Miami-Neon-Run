--!strict
local harness = require("./harness")
local PoliceConfig = require("../src/shared/config/Police")
local RunConfig = require("../src/shared/config/Run")
local CityLayout = require("../src/shared/logic/CityLayout")
local Economy = require("../src/shared/logic/Economy")
local Perks = require("../src/shared/logic/Perks")
local PoliceSim = require("../src/shared/logic/PoliceSim")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local RunSim = require("../src/shared/logic/RunSim")
local Snapshot = require("../src/shared/logic/Snapshot")

local suite: harness.Suite = {}

local function parked(): PoliceSim.Target
	return { x = 0, z = 40, vx = 0, vz = 0, heading = 0, airborne = false }
end

local function newRun(): RunSim.Run
	local stats = Economy.stats(ProfileSchema.default(), "sunny", Perks.none)
	return RunSim.new(CityLayout.generate("beach"), stats, 1, 5, 0)
end

suite["one more cop every second"] = function()
	local layout = CityLayout.generate("beach")
	local sim = PoliceSim.new(1)
	local target = parked()
	target.airborne = true
	for _ = 1, 160 do
		PoliceSim.step(sim, target, layout, 0.125)
	end
	harness.near(sim.launched, PoliceConfig.initialCops + 20)
end

suite["active cops never exceed the cap"] = function()
	local layout = CityLayout.generate("downtown")
	local sim = PoliceSim.new(2)
	local target = parked()
	target.airborne = true
	for _ = 1, 2000 do
		PoliceSim.step(sim, target, layout, 0.1)
	end
	harness.truthy(#sim.cops <= PoliceConfig.maxActive)
	harness.truthy(#sim.cops > 80)
end

suite["new threats appear after their thresholds"] = function()
	local layout = CityLayout.generate("beach")
	local sim = PoliceSim.new(3)
	local target = parked()
	target.airborne = true
	local seen: { [string]: boolean } = {}
	for _ = 1, 1200 do
		PoliceSim.step(sim, target, layout, 0.1)
		for _, cop in sim.cops do
			seen[cop.kind] = true
		end
		if sim.time < PoliceConfig.thresholds.interceptor then
			harness.equal(seen.interceptor, nil)
		end
	end
	harness.truthy(seen.interceptor)
	harness.truthy(seen.swat)
	harness.truthy(PoliceSim.helicopter(sim))
end

suite["a parked car ends up caught"] = function()
	local run = newRun()
	local now = 0
	while run.status == "running" and now < 90 do
		now += 0.1
		RunSim.report(run, { x = 0, z = 40, heading = 0, airborne = false }, now)
		RunSim.step(run, 0.1, now)
	end
	harness.equal(run.status, "down")
	harness.truthy(run.reason == "busted" or run.reason == "wrecked")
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
	harness.truthy(RunSim.revive(run, 10))
	harness.equal(run.health, run.stats.armor)
	run.status = "down"
	harness.equal(RunSim.revive(run, 20), false)
end

suite["combo multiplier is capped"] = function()
	harness.near(RunSim.comboMultiplier(0), 1)
	harness.near(RunSim.comboMultiplier(1000), RunConfig.comboMax)
end

suite["snapshot survives encoding and fits in unreliable packets"] = function()
	local entries = {}
	for id = 1, PoliceConfig.maxActive do
		table.insert(entries, { id = id, kind = "swat", x = -640 + id, z = 123.5, heading = 1.5 })
	end
	local packets = Snapshot.encode(entries)
	local decoded = {}
	for _, packet in packets do
		harness.truthy(buffer.len(packet) < 900)
		for _, entry in Snapshot.decode(packet) do
			table.insert(decoded, entry)
		end
	end
	harness.equal(#decoded, #entries)
	harness.equal(decoded[7].id, 7)
	harness.equal(decoded[7].kind, "swat")
	harness.truthy(math.abs(decoded[7].x - entries[7].x) < 0.05)
	harness.truthy(math.abs(decoded[7].heading - 1.5) < 0.03)
end

return suite
