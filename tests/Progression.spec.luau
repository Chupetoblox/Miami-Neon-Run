--!strict
local harness = require("./harness")
local MissionConfig = require("../src/shared/config/Missions")
local Economy = require("../src/shared/logic/Economy")
local Missions = require("../src/shared/logic/Missions")
local Offline = require("../src/shared/logic/Offline")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Rebirth = require("../src/shared/logic/Rebirth")

local suite: harness.Suite = {}

suite["rebirth needs the requirement and resets cash and upgrades"] = function()
	local data = ProfileSchema.default()
	data.cash = Rebirth.requirement(0) - 1
	harness.equal(Rebirth.perform(data), false)
	data.cars.sunny.upgrades.speed = 4
	data.cash = Rebirth.requirement(0)
	harness.truthy(Rebirth.perform(data))
	harness.equal(data.cash, 0)
	harness.equal(data.rebirths, 1)
	harness.equal(data.cars.sunny.upgrades.speed, nil)
	harness.truthy(data.tokens > 0)
end

suite["each rebirth costs more and multiplies cash"] = function()
	harness.truthy(Rebirth.requirement(1) > Rebirth.requirement(0) * 2)
	local data = ProfileSchema.default()
	data.rebirths = 2
	harness.near(Economy.rebirthMultiplier(data), 2)
end

suite["tree nodes spend tokens up to their cap"] = function()
	local data = ProfileSchema.default()
	harness.equal(Rebirth.buyNode(data, "fortune"), false)
	data.tokens = 1000
	for _ = 1, 10 do
		harness.truthy(Rebirth.buyNode(data, "fortune"))
	end
	harness.equal(Rebirth.buyNode(data, "fortune"), false)
	harness.equal(Rebirth.buyNode(data, "nope"), false)
end

suite["offline earnings have a minimum and a cap"] = function()
	local data = ProfileSchema.default()
	harness.equal(Offline.earnings(data, 5000), 0)
	data.lastSeenAt = 1000
	harness.equal(Offline.earnings(data, 1060), 0)
	local hour = Offline.earnings(data, 1000 + 3600)
	harness.equal(hour, math.floor(Offline.ratePerHour(data)))
	harness.equal(Offline.earnings(data, 1000 + 3600 * 100), hour * Offline.capHours(data))
end

suite["three different missions per day, stable within the day"] = function()
	local data = ProfileSchema.default()
	harness.truthy(Missions.refresh(data, 42, 86400 * 100 + 5))
	harness.equal(#data.missions, 3)
	local first = data.missions[1].id
	harness.equal(Missions.refresh(data, 42, 86400 * 100 + 500), false)
	harness.equal(data.missions[1].id, first)
	harness.truthy(Missions.refresh(data, 42, 86400 * 101))
	local metrics: { [string]: boolean } = {}
	for _, mission in data.missions do
		local metric = assert(MissionConfig.get(mission.id)).metric
		harness.equal(metrics[metric], nil)
		metrics[metric] = true
	end
end

suite["missions progress with runs and pay once"] = function()
	local data = ProfileSchema.default()
	data.missions = {
		{ id = "survive45", progress = 0, claimed = false },
		{ id = "jumps5", progress = 0, claimed = false },
	}
	local summary = { seconds = 30, cash = 0, nearMisses = 0, drift = 0, jumps = 3 }
	Missions.applyRun(data, summary)
	harness.equal(data.missions[1].progress, 30)
	harness.equal(Missions.claim(data, "survive45"), false)
	summary.seconds = 60
	Missions.applyRun(data, summary)
	harness.equal(data.missions[1].progress, 45)
	harness.equal(data.missions[2].progress, 5)
	harness.truthy(Missions.claim(data, "survive45"))
	harness.equal(data.cash, 400)
	harness.equal(Missions.claim(data, "survive45"), false)
end

suite["skip gives a fresh unclaimed set"] = function()
	local data = ProfileSchema.default()
	Missions.refresh(data, 7, 86400 * 3)
	data.missions[1].claimed = true
	Missions.skip(data, 7, 86400 * 3)
	harness.equal(data.missionRoll, 1)
	for _, mission in data.missions do
		harness.equal(mission.claimed, false)
	end
end

return suite
