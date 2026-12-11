--!strict
--[[
	Física arcade del auto en la avenida: avanza solo y el jugador lo mueve de costado.
	El cliente la corre para manejar sin lag; al ser pura se puede testear sin Studio.
]]

local PowerUps = require("../config/PowerUps")
local RunConfig = require("../config/Run")
local TrackConfig = require("../config/Track")
local Powers = require("./Powers")

export type State = {
	x: number,
	-- Distancia recorrida.
	d: number,
	y: number,
	speed: number,
	-- Velocidad lateral.
	vx: number,
	vy: number,
	-- Tanque de nitro de 0 a 1.
	nitro: number,
	boosting: boolean,
	drifting: boolean,
	airborne: boolean,
	-- Segundos que quedan frenado por un golpe o los clavos.
	slowed: number,
	powers: Powers.Active,
}

export type Input = {
	steer: number,
	brake: boolean,
	drift: boolean,
	nitro: boolean,
}

export type Specs = {
	topSpeed: number,
	acceleration: number,
	handling: number,
	nitroSeconds: number,
	nitroRecharge: number,
}

local CarMotion = {}

CarMotion.nitroSpeedMultiplier = 1.4
local GRAVITY = 105
local JUMP_SPEED = 36
local BRAKE_FACTOR = 0.55
local SLOW_FACTOR = 0.55
local BRAKE_POWER = 170
-- Studs por segundo de costado por cada punto de maniobra.
local LATERAL_PER_HANDLING = 23
local LATERAL_RESPONSE = 14

function CarMotion.new(): State
	return {
		x = TrackConfig.laneWidth / 2,
		d = 0,
		y = 0,
		speed = 0,
		vx = 0,
		vy = 0,
		nitro = 1,
		boosting = false,
		drifting = false,
		airborne = false,
		slowed = 0,
		powers = {},
	}
end

-- Velocidad máxima sin nitro, ya con el ritmo del juego aplicado.
function CarMotion.topSpeed(specs: Specs): number
	return specs.topSpeed * RunConfig.speedScale
end

-- Velocidad de crucero: arranca más tranquila y sube con la distancia.
function CarMotion.cruise(specs: Specs, d: number): number
	local progress = math.clamp(d / RunConfig.cruiseRampDistance, 0, 1)
	return CarMotion.topSpeed(specs)
		* (RunConfig.cruiseStart + (1 - RunConfig.cruiseStart) * progress)
end

local function updateNitro(state: State, input: Input, specs: Specs, dt: number)
	state.boosting = input.nitro and state.nitro > 0
	if state.boosting then
		state.nitro = math.max(0, state.nitro - dt / specs.nitroSeconds)
	elseif not input.nitro then
		local driftBonus = if state.drifting then 2.5 else 1
		state.nitro = math.min(1, state.nitro + specs.nitroRecharge * driftBonus * dt)
	end
end

local function accelerate(state: State, input: Input, specs: Specs, dt: number)
	local target = CarMotion.cruise(specs, state.d)
	local turbo = Powers.has(state.powers, "turbo")
	if turbo then
		target *= PowerUps.turboSpeed
	elseif state.boosting then
		target *= CarMotion.nitroSpeedMultiplier
	elseif input.brake then
		target *= BRAKE_FACTOR
	end
	if state.slowed > 0 then
		target *= SLOW_FACTOR
	end
	if state.speed < target then
		local power = specs.acceleration
			* RunConfig.speedScale
			* (if state.boosting or turbo then 2.4 else 1)
		state.speed = math.min(target, state.speed + power * dt)
	else
		state.speed = math.max(target, state.speed - BRAKE_POWER * dt)
	end
end

local function steer(state: State, input: Input, specs: Specs, grip: number, dt: number)
	local turn = math.clamp(input.steer, -1, 1)
	local reach = specs.handling * LATERAL_PER_HANDLING * (if input.drift then 1.35 else 1)
	local response = LATERAL_RESPONSE * grip * (if input.drift then 0.55 else 1)
	if state.airborne then
		response *= 0.35
	end
	state.vx += (turn * reach - state.vx) * math.min(1, response * dt)
	state.drifting = input.drift and not state.airborne and math.abs(state.vx) > 14
	state.x += state.vx * dt
	local limit = TrackConfig.halfWidth - RunConfig.carHalfWidth
	if math.abs(state.x) > limit then
		state.x = math.clamp(state.x, -limit, limit)
		state.vx = 0
	end
end

-- Devuelve true el instante en que aterriza.
local function fly(state: State, dt: number): boolean
	state.vy -= GRAVITY * dt
	state.y += state.vy * dt
	if state.y > 0 then
		return false
	end
	state.y = 0
	state.vy = 0
	state.airborne = false
	return true
end

function CarMotion.step(
	state: State,
	input: Input,
	specs: Specs,
	grip: number,
	dt: number
): { landed: boolean }
	state.slowed = math.max(0, state.slowed - dt)
	Powers.tick(state.powers, dt)
	updateNitro(state, input, specs, dt)
	accelerate(state, input, specs, dt)
	steer(state, input, specs, grip, dt)
	local landed = false
	if state.airborne then
		landed = fly(state, dt)
	end
	state.d += state.speed * dt
	return { landed = landed }
end

function CarMotion.jump(state: State)
	if not state.airborne then
		state.airborne = true
		state.vy = JUMP_SPEED
		state.y = 0.1
	end
end

-- Golpe contra un obstáculo: pierde velocidad un momento.
function CarMotion.crash(state: State)
	state.speed *= 0.5
	state.slowed = RunConfig.crashSlowSeconds
end

return CarMotion
