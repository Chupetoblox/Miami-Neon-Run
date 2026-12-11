--!strict
--[[
	Anti exploit: valida las posiciones que manda el cliente. Usa un presupuesto de
	distancia que se recarga con la velocidad máxima del auto, así un salto o una
	velocidad imposible se descartan y suman faltas.
]]

local RunConfig = require("../config/Run")
local CityLayout = require("./CityLayout")

export type Report = {
	x: number,
	z: number,
	heading: number,
	airborne: boolean,
}

export type Track = {
	x: number,
	z: number,
	heading: number,
	vx: number,
	vz: number,
	airborne: boolean,
	time: number,
	budget: number,
	strikes: number,
	-- Último momento en que pasó por una rampa: solo entonces puede estar en el aire.
	rampTime: number,
}

local TrackValidator = {}

local MAX_ELAPSED = 1
local MAX_AIR_SECONDS = 2.2

function TrackValidator.new(x: number, z: number, heading: number, now: number): Track
	return {
		x = x,
		z = z,
		heading = heading,
		vx = 0,
		vz = 0,
		airborne = false,
		time = now,
		budget = RunConfig.distanceSlack,
		strikes = 0,
		rampTime = -math.huge,
	}
end

local function insideBuilding(layout: CityLayout.Layout, x: number, z: number): boolean
	local px, pz = CityLayout.collide(layout, x, z, RunConfig.carRadius)
	return (px - x) ^ 2 + (pz - z) ^ 2 > 6 ^ 2
end

function TrackValidator.accept(
	track: Track,
	report: Report,
	maxSpeed: number,
	layout: CityLayout.Layout,
	now: number
): boolean
	local elapsed = math.clamp(now - track.time, 0, MAX_ELAPSED)
	local allowed = maxSpeed * RunConfig.speedTolerance
	local ceiling = allowed * 0.5 + RunConfig.distanceSlack
	track.budget = math.min(ceiling, track.budget + allowed * elapsed)
	track.time = now

	local distance = math.sqrt((report.x - track.x) ^ 2 + (report.z - track.z) ^ 2)
	local grounded = not report.airborne
	if distance > track.budget or (grounded and insideBuilding(layout, report.x, report.z)) then
		track.strikes += 1
		track.vx, track.vz = 0, 0
		return false
	end
	track.budget -= distance
	track.strikes = math.max(0, track.strikes - elapsed * 0.5)
	if elapsed > 0.01 then
		-- Suavizado: los reportes llegan con jitter.
		track.vx += ((report.x - track.x) / elapsed - track.vx) * 0.5
		track.vz += ((report.z - track.z) / elapsed - track.vz) * 0.5
	end
	track.x, track.z, track.heading = report.x, report.z, report.heading

	if CityLayout.rampAt(layout, report.x, report.z, CityLayout.rampRadius + 12) then
		track.rampTime = now
	end
	track.airborne = report.airborne and now - track.rampTime < MAX_AIR_SECONDS
	return true
end

function TrackValidator.cheating(track: Track): boolean
	return track.strikes > RunConfig.maxStrikes
end

return TrackValidator
