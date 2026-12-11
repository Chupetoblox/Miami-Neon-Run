--!strict
--[[
	Anti exploit: valida las posiciones que manda el cliente. Usa un presupuesto de
	distancia que se recarga con la velocidad máxima del auto, así un salto o una
	velocidad imposible se descartan y suman faltas.
]]

local RunConfig = require("../config/Run")
local TrackConfig = require("../config/Track")

export type Report = {
	x: number,
	d: number,
	airborne: boolean,
}

export type Track = {
	x: number,
	d: number,
	speed: number,
	airborne: boolean,
	time: number,
	budget: number,
	strikes: number,
	-- Último momento en que pasó por una rampa: solo entonces puede estar en el aire.
	rampTime: number,
}

local TrackValidator = {}

local MAX_ELAPSED = 1
local MAX_AIR_SECONDS = 1.3

function TrackValidator.new(x: number, now: number): Track
	return {
		x = x,
		d = 0,
		speed = 0,
		airborne = false,
		time = now,
		budget = RunConfig.distanceSlack,
		strikes = 0,
		rampTime = -math.huge,
	}
end

function TrackValidator.accept(track: Track, report: Report, maxSpeed: number, now: number): boolean
	local elapsed = math.clamp(now - track.time, 0, MAX_ELAPSED)
	local allowed = maxSpeed * RunConfig.speedTolerance
	local ceiling = allowed * 0.5 + RunConfig.distanceSlack
	track.budget = math.min(ceiling, track.budget + allowed * elapsed)
	track.time = now

	local advance = report.d - track.d
	if advance < -1 or advance > track.budget or math.abs(report.x) > TrackConfig.halfWidth then
		track.strikes += 1
		return false
	end
	advance = math.max(0, advance)
	track.budget -= advance
	track.strikes = math.max(0, track.strikes - elapsed * 0.5)
	if elapsed > 0.01 then
		-- Suavizado: los reportes llegan con jitter.
		track.speed += (advance / elapsed - track.speed) * 0.4
	end
	track.x = report.x
	track.d += advance
	track.airborne = report.airborne and now - track.rampTime < MAX_AIR_SECONDS
	return true
end

function TrackValidator.cheating(track: Track): boolean
	return track.strikes > RunConfig.maxStrikes
end

return TrackValidator
