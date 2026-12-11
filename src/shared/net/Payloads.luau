--!strict
-- Formas de los mensajes y validadores de lo que llega del cliente.

local Economy = require("../logic/Economy")
local Guard = require("../logic/Guard")
local Perks = require("../logic/Perks")
local ProfileSchema = require("../logic/ProfileSchema")
local RunSim = require("../logic/RunSim")
local TrackValidator = require("../logic/TrackValidator")

export type Profile = {
	data: ProfileSchema.ProfileData,
	perks: Perks.Perks,
	passes: { [string]: boolean },
	-- Plata del alquiler que se acreditó al entrar (0 si ninguna).
	offlineCash: number,
	-- PolicyService permite mostrar ofertas emergentes.
	offersAllowed: boolean,
}

export type RunStarted = {
	zoneId: string,
	carId: string,
	stats: Economy.Stats,
	eventId: string,
}

export type RunState = {
	seconds: number,
	cops: number,
	health: number,
	maxHealth: number,
	cash: number,
	combo: number,
	multiplier: number,
	-- 0 a 1: cuánto falta para quedar atrapado.
	busted: number,
	helicopter: boolean,
	pickups: { RunSim.Pickup },
	spikes: { { id: number, x: number, z: number, heading: number, life: number } },
}

export type RunDown = {
	reason: string,
	seconds: number,
	canContinue: boolean,
	productKey: string,
	owned: number,
	window: number,
	-- Segundos que faltaban para el récord (nil si ya no importa).
	recordGap: number?,
}

export type RunEnded = {
	reason: string,
	zoneId: string,
	seconds: number,
	cops: number,
	evaded: number,
	cash: number,
	best: number,
	newRecord: boolean,
	nearMisses: number,
	jumps: number,
	unlockedCars: { string },
}

export type CityEvent = { id: string, name: string, banner: string, grip: number, seconds: number }

export type LeaderboardRow = { name: string, seconds: number, continued: boolean }

export type Leaderboard = { server: { LeaderboardRow }, global: { LeaderboardRow } }

export type Offer = { kind: "starterPack" | "record" | "zone", zoneId: string? }

export type PurchaseRequest = { kind: "pass" | "product" | "cosmetic", key: string }

local Payloads = {}

local MAX_ID = 32

-- Peticiones sin datos: cualquier argumento vale.
function Payloads.parseEmpty(): boolean?
	return true
end

function Payloads.parseId(value: unknown): string?
	return Guard.shortString(value, MAX_ID)
end

function Payloads.parseUpgrade(value: unknown): { carId: string, upgradeId: string }?
	if type(value) ~= "table" then
		return nil
	end
	local carId = Guard.shortString((value :: any).carId, MAX_ID)
	local upgradeId = Guard.shortString((value :: any).upgradeId, MAX_ID)
	if not carId or not upgradeId then
		return nil
	end
	return { carId = carId, upgradeId = upgradeId }
end

local function finite(value: unknown): number?
	if type(value) ~= "number" or value ~= value or math.abs(value) > 1e5 then
		return nil
	end
	return value
end

function Payloads.parseReport(value: unknown): TrackValidator.Report?
	if type(value) ~= "table" then
		return nil
	end
	local report = value :: any
	local x, z, heading = finite(report.x), finite(report.z), finite(report.heading)
	if not x or not z or not heading then
		return nil
	end
	return { x = x, z = z, heading = heading, airborne = report.airborne == true }
end

function Payloads.parsePurchase(value: unknown): PurchaseRequest?
	if type(value) ~= "table" then
		return nil
	end
	local kind = (value :: any).kind
	local key = Guard.shortString((value :: any).key, MAX_ID)
	if not key or (kind ~= "pass" and kind ~= "product" and kind ~= "cosmetic") then
		return nil
	end
	return { kind = kind, key = key }
end

return Payloads
