--!strict
--[[
	Física arcade del auto en el plano. El cliente la corre para manejar sin lag;
	al ser pura se puede testear sin Studio.
	Orientación: igual que CFrame.Angles(0, heading, 0).
]]

local RunConfig = require("../config/Run")
local CityLayout = require("./CityLayout")

export type State = {
	x: number,
	z: number,
	y: number,
	heading: number,
	vx: number,
	vz: number,
	vy: number,
	-- Tanque de nitro de 0 a 1.
	nitro: number,
	boosting: boolean,
	drifting: boolean,
	airborne: boolean,
	-- Segundos que quedan con las gomas pinchadas.
	slowed: number,
}

export type Input = {
	throttle: number,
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

export type StepResult = {
	-- Velocidad con la que se estrelló contra algo (0 si no).
	impact: number,
	jumped: boolean,
	landed: boolean,
}

local CarMotion = {}

CarMotion.nitroSpeedMultiplier = 1.4
local GRAVITY = 140
local BRAKE_POWER = 120
local REVERSE_SPEED = 35
local GRIP = 8.5
local DRIFT_GRIP = 1.7
local MINIMUM_JUMP_SPEED = 40

function CarMotion.new(x: number, z: number, heading: number): State
	return {
		x = x,
		z = z,
		y = 0,
		heading = heading,
		vx = 0,
		vz = 0,
		vy = 0,
		nitro = 1,
		boosting = false,
		drifting = false,
		airborne = false,
		slowed = 0,
	}
end

function CarMotion.speed(state: State): number
	return math.sqrt(state.vx * state.vx + state.vz * state.vz)
end

local function updateNitro(state: State, input: Input, specs: Specs, dt: number)
	state.boosting = input.nitro and state.nitro > 0 and not state.airborne
	if state.boosting then
		state.nitro = math.max(0, state.nitro - dt / specs.nitroSeconds)
	elseif not input.nitro then
		local driftBonus = if state.drifting then 2.5 else 1
		state.nitro = math.min(1, state.nitro + specs.nitroRecharge * driftBonus * dt)
	end
end

local function throttle(
	state: State,
	input: Input,
	specs: Specs,
	forward: number,
	dt: number
): number
	local top = specs.topSpeed
		* (if state.boosting then CarMotion.nitroSpeedMultiplier else 1)
		* (if state.slowed > 0 then 0.5 else 1)
	if input.brake then
		if forward > 0 then
			return forward - BRAKE_POWER * dt
		end
		return math.max(-REVERSE_SPEED, forward - specs.acceleration * 0.7 * dt)
	end
	if forward > top then
		return forward - (forward - top) * math.min(1, 1.8 * dt)
	end
	local push = if state.boosting then 1 else math.clamp(input.throttle, 0, 1)
	if push <= 0 then
		return forward * (1 - math.min(1, 0.7 * dt))
	end
	local power = specs.acceleration * (if state.boosting then 2.4 else 1) * push
	return math.min(top, forward + power * dt)
end

local function drive(state: State, input: Input, specs: Specs, grip: number, dt: number)
	local current = state.vx * -math.sin(state.heading) + state.vz * -math.cos(state.heading)
	local authority = math.clamp(math.abs(current) / 28, 0, 1)
	local direction = if current < -1 then -1 else 1
	local turn = math.clamp(input.steer, -1, 1)
		* specs.handling
		* (if input.drift then 1.45 else 1)
		* authority
		* direction
	state.heading = (state.heading - turn * dt) % (math.pi * 2)

	local fx, fz = -math.sin(state.heading), -math.cos(state.heading)
	local rx, rz = math.cos(state.heading), -math.sin(state.heading)
	local forward = state.vx * fx + state.vz * fz
	local lateral = state.vx * rx + state.vz * rz
	local hold = (if input.drift then DRIFT_GRIP else GRIP) * grip
	local kept = lateral * math.exp(-hold * dt)
	-- Arcade: parte de lo que se pierde de costado vuelve como avance.
	forward += math.abs(lateral - kept) * 0.35 * (if forward >= 0 then 1 else -1)
	forward = throttle(state, input, specs, forward, dt)
	state.vx = fx * forward + rx * kept
	state.vz = fz * forward + rz * kept
	state.drifting = input.drift and math.abs(kept) > 9 and forward > 30
end

local function fly(state: State, input: Input, dt: number): boolean
	state.heading = (state.heading - math.clamp(input.steer, -1, 1) * 0.9 * dt) % (math.pi * 2)
	state.vy -= GRAVITY * dt
	state.y += state.vy * dt
	state.drifting = false
	if state.y > 0 then
		return false
	end
	state.y = 0
	state.vy = 0
	state.airborne = false
	return true
end

local function collide(state: State, layout: CityLayout.Layout): number
	local x, z, nx, nz = CityLayout.collide(layout, state.x, state.z, RunConfig.carRadius)
	state.x, state.z = x, z
	if nx == 0 and nz == 0 then
		return 0
	end
	local into = -(state.vx * nx + state.vz * nz)
	if into <= 0 then
		return 0
	end
	-- Rebota un poco y conserva la velocidad paralela a la pared.
	state.vx += nx * into * 1.3
	state.vz += nz * into * 1.3
	return into
end

function CarMotion.step(
	state: State,
	input: Input,
	specs: Specs,
	grip: number,
	layout: CityLayout.Layout,
	dt: number
): StepResult
	local result = { impact = 0, jumped = false, landed = false }
	state.slowed = math.max(0, state.slowed - dt)
	updateNitro(state, input, specs, dt)
	if state.airborne then
		result.landed = fly(state, input, dt)
	else
		drive(state, input, specs, grip, dt)
	end
	state.x += state.vx * dt
	state.z += state.vz * dt
	if state.y < 8 then
		result.impact = collide(state, layout)
	end
	local speed = CarMotion.speed(state)
	if
		not state.airborne
		and speed > MINIMUM_JUMP_SPEED
		and CityLayout.rampAt(layout, state.x, state.z, CityLayout.rampRadius)
	then
		state.airborne = true
		state.vy = 22 + speed * 0.28
		state.y = 0.1
		result.jumped = true
	end
	return result
end

-- Golpe de un patrullero: frena y empuja.
function CarMotion.knock(state: State, nx: number, nz: number, strength: number)
	state.vx = state.vx * 0.6 + nx * strength
	state.vz = state.vz * 0.6 + nz * strength
end

return CarMotion
