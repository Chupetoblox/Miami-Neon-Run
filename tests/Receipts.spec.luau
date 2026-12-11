--!strict
local harness = require("./harness")
local Monetization = require("../src/shared/config/Monetization")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Receipts = require("../src/shared/logic/Receipts")

local suite: harness.Suite = {}

local function buy(data: ProfileSchema.ProfileData, id: string, key: string): string
	return Receipts.apply(data, id, { kind = "product", key = key }, 1, 86400)
end

suite["the same receipt grants only once"] = function()
	local data = ProfileSchema.default()
	harness.equal(buy(data, "r1", "cashSmall"), "granted")
	harness.equal(buy(data, "r1", "cashSmall"), "duplicate")
	harness.equal(data.cash, 5000)
end

suite["unknown products are not recorded"] = function()
	local data = ProfileSchema.default()
	harness.equal(buy(data, "r2", "nothing"), "unknown")
	harness.equal(Receipts.has(data, "r2"), false)
	harness.equal(Receipts.lookup(0), nil)
	harness.equal(Receipts.lookup(123456), nil)
end

suite["starter pack grants cash, cosmetics and flags itself"] = function()
	local data = ProfileSchema.default()
	buy(data, "r3", "starterPack")
	harness.truthy(data.starterPackBought)
	harness.truthy(data.cosmetics.skin_sunsetchrome)
	harness.truthy(data.cosmetics.glow_hotpink)
	harness.equal(data.cash, 12000)
end

suite["continue, boost and mission skip products work"] = function()
	local data = ProfileSchema.default()
	buy(data, "a", "continueSmall")
	buy(data, "b", "boost")
	buy(data, "c", "skipMissions")
	harness.equal(data.continues, 1)
	harness.equal(data.boostSeconds, 900)
	harness.equal(#data.missions, 3)
end

suite["duplicate cosmetic purchase is compensated with cash"] = function()
	local data = ProfileSchema.default()
	local purchase: Receipts.Purchase = { kind = "cosmetic", id = "skin_lime" }
	Receipts.apply(data, "x", purchase, 1, 0)
	harness.equal(data.cash, 0)
	Receipts.apply(data, "y", purchase, 1, 0)
	harness.truthy(data.cash > 0)
end

suite["cash ladder gives better value on bigger packs"] = function()
	local previous = 0
	for _, key in { "cashSmall", "cashMedium", "cashLarge" } do
		local product = assert(Monetization.product(key))
		local value = assert(product.grant.cash, "pack without cash") / product.price
		harness.truthy(value > previous)
		previous = value
	end
end

suite["continue price escalates with run length"] = function()
	harness.equal(Monetization.continueProduct(10), "continueSmall")
	harness.equal(Monetization.continueProduct(70), "continueMedium")
	harness.equal(Monetization.continueProduct(500), "continueLarge")
end

return suite
