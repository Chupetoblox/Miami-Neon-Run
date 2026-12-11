--!strict
local harness = require("./harness")
local Cars = require("../src/shared/config/Cars")
local Cosmetics = require("../src/shared/config/Cosmetics")
local Upgrades = require("../src/shared/config/Upgrades")
local Economy = require("../src/shared/logic/Economy")
local Perks = require("../src/shared/logic/Perks")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")

local suite: harness.Suite = {}

suite["upgrade costs grow exponentially and stop at max level"] = function()
	for _, upgrade in Upgrades.list do
		local previous = 0
		for level = 0, upgrade.maxLevel - 1 do
			local cost = assert(Economy.upgradeCost(upgrade.id, level))
			harness.truthy(cost > previous)
			previous = cost
		end
		harness.equal(Economy.upgradeCost(upgrade.id, upgrade.maxLevel), nil)
	end
end

suite["first upgrade is affordable within the first runs"] = function()
	harness.truthy(assert(Economy.upgradeCost("magnet", 0)) <= 150)
end

suite["buying an upgrade spends cash and raises the stat"] = function()
	local data = ProfileSchema.default()
	data.cash = 1000
	local before = Economy.stats(data, "sunny", Perks.none).topSpeed
	harness.truthy(Economy.buyUpgrade(data, "sunny", "speed"))
	harness.equal(data.cash, 1000 - assert(Economy.upgradeCost("speed", 0)))
	harness.truthy(Economy.stats(data, "sunny", Perks.none).topSpeed > before)
end

suite["cannot buy without cash or for a car not owned"] = function()
	local data = ProfileSchema.default()
	harness.equal(Economy.buyUpgrade(data, "sunny", "speed"), false)
	data.cash = 1e9
	harness.equal(Economy.buyUpgrade(data, "phantom", "speed"), false)
end

suite["cars are bought once and secrets cannot be bought"] = function()
	local data = ProfileSchema.default()
	data.cash = 1e9
	harness.truthy(Economy.buyCar(data, "brute"))
	harness.equal(data.equippedCar, "brute")
	harness.equal(Economy.buyCar(data, "brute"), false)
	harness.equal(Economy.buyCar(data, "gatorking"), false)
end

suite["secret car unlocks by surviving in its zone"] = function()
	local data = ProfileSchema.default()
	local car = assert(Cars.get("gatorking"), "missing secret car")
	local rule = assert(car.unlock, "secret car without rule")
	harness.equal(#Economy.unlockSecrets(data, rule.zone, rule.seconds - 1), 0)
	harness.equal(#Economy.unlockSecrets(data, "beach", 999), 0)
	harness.equal(#Economy.unlockSecrets(data, rule.zone, rule.seconds), 1)
	harness.truthy(data.cars.gatorking)
end

suite["passes double cash and widen the magnet"] = function()
	local data = ProfileSchema.default()
	local base = Economy.stats(data, "sunny", Perks.none)
	local paid = Economy.stats(data, "sunny", Perks.from({ doubleCash = true, autoCollect = true }))
	harness.near(paid.cashMultiplier, base.cashMultiplier * 2)
	harness.truthy(paid.magnet > base.magnet)
end

suite["zones require payment before being selected"] = function()
	local data = ProfileSchema.default()
	harness.equal(Economy.selectZone(data, "port"), false)
	data.cash = 3000
	harness.truthy(Economy.buyZone(data, "downtown"))
	harness.equal(data.selectedZone, "downtown")
	harness.truthy(Economy.selectZone(data, "beach"))
end

suite["underglow pack unlocks glows without saving them"] = function()
	local data = ProfileSchema.default()
	local pack = Perks.from({ underglowPack = true })
	harness.equal(Economy.toggleCosmetic(data, "glow_violet", Perks.none), false)
	harness.truthy(Economy.toggleCosmetic(data, "glow_violet", pack))
	harness.equal(data.cosmetics.glow_violet, nil)
end

suite["robux cosmetics cannot be bought with cash"] = function()
	local data = ProfileSchema.default()
	data.cash = 1e9
	harness.equal(Economy.buyCosmetic(data, "skin_goldrush"), false)
	harness.truthy(Economy.buyCosmetic(data, "skin_midnight"))
end

suite["cosmetic robux ladder runs from 19 to 2999"] = function()
	local lowest, highest = math.huge, 0
	for _, cosmetic in Cosmetics.list do
		if cosmetic.robux then
			lowest = math.min(lowest, cosmetic.robux)
			highest = math.max(highest, cosmetic.robux)
		end
	end
	harness.equal(lowest, 19)
	harness.equal(highest, 2999)
end

return suite
