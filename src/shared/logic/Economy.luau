--!strict
-- Curvas de precio, stats efectivas y compras. Todo puro: el server es quien lo ejecuta.

local Cars = require("../config/Cars")
local Cosmetics = require("../config/Cosmetics")
local RebirthConfig = require("../config/Rebirth")
local Upgrades = require("../config/Upgrades")
local Zones = require("../config/Zones")
local Perks = require("./Perks")
local ProfileSchema = require("./ProfileSchema")

export type Stats = {
	topSpeed: number,
	acceleration: number,
	handling: number,
	nitroSeconds: number,
	nitroRecharge: number,
	armor: number,
	-- Multiplicador de daño recibido (1 = normal).
	damageTaken: number,
	magnet: number,
	cashMultiplier: number,
	nearMissMultiplier: number,
	driftMultiplier: number,
}

local Economy = {}

function Economy.upgradeCost(upgradeId: string, level: number): number?
	local upgrade = Upgrades.get(upgradeId)
	if not upgrade or level >= upgrade.maxLevel then
		return nil
	end
	return math.floor(upgrade.baseCost * upgrade.growth ^ level + 0.5)
end

function Economy.rebirthMultiplier(data: ProfileSchema.ProfileData): number
	local fortune = data.rebirthTree.fortune or 0
	local node = assert(RebirthConfig.node("fortune"))
	return (1 + data.rebirths * RebirthConfig.multiplierPerRebirth) * (1 + fortune * node.perLevel)
end

local function treeBonus(data: ProfileSchema.ProfileData, id: string): number
	local node = assert(RebirthConfig.node(id))
	return (data.rebirthTree[id] or 0) * node.perLevel
end

local function upgradeFactor(save: ProfileSchema.CarSave, id: string): number
	local upgrade = assert(Upgrades.get(id))
	return 1 + (save.upgrades[id] or 0) * upgrade.perLevel
end

-- Stats del auto equipado con mejoras, perk, árbol de rebirth y passes.
function Economy.stats(data: ProfileSchema.ProfileData, carId: string, perks: Perks.Perks): Stats
	local car = Cars.get(carId) or assert(Cars.get(Cars.starterId))
	local save = data.cars[car.id] or { upgrades = {} }
	local kind, value = car.perk.kind, car.perk.value
	local function perk(wanted: string): number
		return if kind == wanted then value else 0
	end
	return {
		topSpeed = car.topSpeed * upgradeFactor(save, "speed"),
		acceleration = car.acceleration * upgradeFactor(save, "acceleration"),
		handling = car.handling * upgradeFactor(save, "handling"),
		nitroSeconds = car.nitro * upgradeFactor(save, "nitro"),
		nitroRecharge = 0.12
			* (1 + perk("nitro") + treeBonus(data, "afterburn"))
			* perks.nitroRechargeMultiplier,
		armor = car.armor * upgradeFactor(save, "armor") * (1 + treeBonus(data, "chassis")),
		damageTaken = 1 - perk("armor"),
		magnet = car.magnet * upgradeFactor(save, "magnet") * (1 + perk("magnet"))
			+ perks.magnetBonus,
		cashMultiplier = (1 + perk("cash")) * perks.cashMultiplier * Economy.rebirthMultiplier(
			data
		),
		nearMissMultiplier = 1 + perk("nearMiss"),
		driftMultiplier = 1 + perk("drift"),
	}
end

local function spend(data: ProfileSchema.ProfileData, price: number): boolean
	if data.cash < price then
		return false
	end
	data.cash -= price
	return true
end

function Economy.buyUpgrade(
	data: ProfileSchema.ProfileData,
	carId: string,
	upgradeId: string
): boolean
	local save = data.cars[carId]
	if not save then
		return false
	end
	local level = save.upgrades[upgradeId] or 0
	local cost = Economy.upgradeCost(upgradeId, level)
	if not cost or not spend(data, cost) then
		return false
	end
	save.upgrades[upgradeId] = level + 1
	return true
end

function Economy.buyCar(data: ProfileSchema.ProfileData, carId: string): boolean
	local car = Cars.get(carId)
	if not car or car.unlock or data.cars[carId] or not spend(data, car.price) then
		return false
	end
	data.cars[carId] = { upgrades = {} }
	data.equippedCar = carId
	return true
end

function Economy.equipCar(data: ProfileSchema.ProfileData, carId: string): boolean
	if not data.cars[carId] then
		return false
	end
	data.equippedCar = carId
	return true
end

function Economy.buyZone(data: ProfileSchema.ProfileData, zoneId: string): boolean
	local zone = Zones.get(zoneId)
	if not zone or data.zones[zoneId] or not spend(data, zone.price) then
		return false
	end
	data.zones[zoneId] = true
	data.selectedZone = zoneId
	return true
end

function Economy.selectZone(data: ProfileSchema.ProfileData, zoneId: string): boolean
	if not data.zones[zoneId] then
		return false
	end
	data.selectedZone = zoneId
	return true
end

function Economy.owns(
	data: ProfileSchema.ProfileData,
	cosmeticId: string,
	perks: Perks.Perks
): boolean
	local cosmetic = Cosmetics.get(cosmeticId)
	if not cosmetic then
		return false
	end
	return data.cosmetics[cosmeticId] == true
		or (perks.underglowPack and cosmetic.inUnderglowPack == true)
end

function Economy.buyCosmetic(data: ProfileSchema.ProfileData, cosmeticId: string): boolean
	local cosmetic = Cosmetics.get(cosmeticId)
	if not cosmetic or not cosmetic.cash or data.cosmetics[cosmeticId] then
		return false
	end
	if not spend(data, cosmetic.cash) then
		return false
	end
	data.cosmetics[cosmeticId] = true
	data.equipped[cosmetic.slot] = cosmeticId
	return true
end

-- Equipar lo ya equipado lo saca.
function Economy.toggleCosmetic(
	data: ProfileSchema.ProfileData,
	cosmeticId: string,
	perks: Perks.Perks
): boolean
	local cosmetic = Cosmetics.get(cosmeticId)
	if not cosmetic or not Economy.owns(data, cosmeticId, perks) then
		return false
	end
	data.equipped[cosmetic.slot] = if data.equipped[cosmetic.slot] == cosmeticId
		then nil :: any
		else cosmeticId
	return true
end

-- Autos secretos ganados al terminar una run. Devuelve los recién desbloqueados.
function Economy.unlockSecrets(
	data: ProfileSchema.ProfileData,
	zoneId: string,
	seconds: number
): { string }
	local unlocked = {}
	for _, car in Cars.list do
		local rule = car.unlock
		if rule and not data.cars[car.id] and rule.zone == zoneId and seconds >= rule.seconds then
			data.cars[car.id] = { upgrades = {} }
			table.insert(unlocked, car.id)
		end
	end
	return unlocked
end

return Economy
