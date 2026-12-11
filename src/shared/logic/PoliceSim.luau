--!strict
--[[
	Simulación de la persecución en el plano. La corre el server (es autoritativa);
	el cliente solo dibuja. Lejos del jugador se simplifica para aguantar 100+.
]]

local Config = require("../config/Police")
local RunConfig = require("../config/Run")
local CityLayout = require("./CityLayout")
local Rng = require("./Rng")

export type Cop = {
	id: number,
	kind: Config.Kind,
	x: number,
	z: number,
	heading: number,
	speed: number,
	cooldown: number,
	stun: number,
	-- Pasó cerca del jugador y todavía no chocó (posible near miss).
	close: boolean,
	-- Los de bloqueo esperan quietos hasta que el jugador se acerca.
	holding: boolean,
}

export type Spike = { id: number, x: number, z: number, heading: number, life: number }

export type Target = {
	x: number,
	z: number,
	vx: number,
	vz: number,
	heading: number,
	airborne: boolean,
}

export type Event =
	{ kind: "hit", damage: number, x: number, z: number }
	| { kind: "nearMiss" }
	| { kind: "spikeHit", damage: number }
	| { kind: "wrecked", x: number, z: number }

export type Sim = {
	cops: { Cop },
	spikes: { Spike },
	-- Total que se sumó a la persecución: es el "COPS: N" de la pantalla.
	launched: number,
	evaded: number,
	time: number,
	nextId: number,
	spawnTimer: number,
	blockadeTimer: number,
	spikeTimer: number,
	swatCounter: number,
	rng: Rng.Rng,
}

local PoliceSim = {}

local SPIKE_RADIUS = 9
local SPIKE_LIFE = 18
local NEAR_MISS_SPEED = 38

function PoliceSim.new(seed: number): Sim
	return {
		cops = {},
		spikes = {},
		launched = 0,
		evaded = 0,
		time = 0,
		nextId = 1,
		spawnTimer = 0,
		blockadeTimer = 0,
		spikeTimer = 0,
		swatCounter = 0,
		rng = Rng.new(seed),
	}
end

function PoliceSim.helicopter(sim: Sim): boolean
	return sim.time >= Config.thresholds.helicopter
end

function PoliceSim.speedFor(sim: Sim, kind: Config.Kind): number
	local base = math.min(Config.maxSpeed, Config.baseSpeed + sim.time * Config.speedPerSecond)
	local bonus = if PoliceSim.helicopter(sim) then Config.helicopterSpeedBonus else 1
	return base * Config.kinds[kind].speedFactor * bonus
end

local function snapToRoad(layout: CityLayout.Layout, x: number, z: number): (number, number)
	local limit = layout.half
	x, z = math.clamp(x, -limit, limit), math.clamp(z, -limit, limit)
	local roadX = CityLayout.nearestRoadX(layout, x)
	local roadZ = CityLayout.nearestRoadZ(layout, z)
	if math.abs(roadX - x) < math.abs(roadZ - z) then
		return roadX, z
	end
	return x, roadZ
end

local function addCop(
	sim: Sim,
	kind: Config.Kind,
	x: number,
	z: number,
	heading: number,
	holding: boolean
)
	table.insert(sim.cops, {
		id = sim.nextId,
		kind = kind,
		x = x,
		z = z,
		heading = heading,
		speed = if holding then 0 else PoliceSim.speedFor(sim, kind) * 0.8,
		cooldown = 0,
		stun = 0,
		close = false,
		holding = holding,
	})
	sim.nextId = sim.nextId % 16000 + 1
end

local function chooseKind(sim: Sim): Config.Kind
	if sim.time >= Config.thresholds.swat then
		sim.swatCounter += 1
		if sim.swatCounter % Config.swatEvery == 0 then
			return "swat"
		end
	end
	if sim.time >= Config.thresholds.interceptor and sim.rng.number() < Config.interceptorShare then
		return "interceptor"
	end
	return "patrol"
end

-- Detrás del auto, fuera de lo que ve la cámara.
local function spawnBehind(sim: Sim, target: Target, layout: CityLayout.Layout)
	local x, z = target.x, target.z
	for _ = 1, 6 do
		local angle = target.heading + math.pi + sim.rng.range(-1.4, 1.4)
		local distance = sim.rng.range(Config.spawnDistanceMin, Config.spawnDistanceMax)
		x, z = snapToRoad(
			layout,
			target.x - math.sin(angle) * distance,
			target.z - math.cos(angle) * distance
		)
		if (x - target.x) ^ 2 + (z - target.z) ^ 2 > (Config.spawnDistanceMin * 0.75) ^ 2 then
			break
		end
	end
	local heading = math.atan2(-(target.x - x), -(target.z - z))
	addCop(sim, chooseKind(sim), x, z, heading, false)
end

local function trim(sim: Sim, target: Target)
	while #sim.cops > Config.maxActive do
		local worst, worstDistance = 1, -1
		for index, cop in sim.cops do
			local distance = (cop.x - target.x) ^ 2 + (cop.z - target.z) ^ 2
			if distance > worstDistance then
				worst, worstDistance = index, distance
			end
		end
		table.remove(sim.cops, worst)
		sim.evaded += 1
	end
end

local function aheadOfTarget(target: Target, distance: number): (number, number)
	return target.x - math.sin(target.heading) * distance,
		target.z - math.cos(target.heading) * distance
end

local function spawnBlockade(sim: Sim, target: Target, layout: CityLayout.Layout)
	local ax, az = aheadOfTarget(target, Config.blockadeAhead)
	local x, z = snapToRoad(layout, ax, az)
	if (x - target.x) ^ 2 + (z - target.z) ^ 2 < (Config.blockadeAhead * 0.6) ^ 2 then
		return
	end
	local rx, rz = math.cos(target.heading), -math.sin(target.heading)
	for slot = 1, Config.blockadeSize do
		local offset = (slot - (Config.blockadeSize + 1) / 2) * 11
		addCop(sim, "blocker", x + rx * offset, z + rz * offset, target.heading + math.pi / 2, true)
	end
end

local function dropSpikes(sim: Sim, target: Target, layout: CityLayout.Layout)
	local ax, az = aheadOfTarget(target, Config.spikesAhead)
	local x, z = snapToRoad(layout, ax, az)
	table.insert(
		sim.spikes,
		{ id = sim.nextId, x = x, z = z, heading = target.heading, life = SPIKE_LIFE }
	)
	sim.nextId = sim.nextId % 16000 + 1
end

local function schedule(sim: Sim, target: Target, layout: CityLayout.Layout, dt: number)
	if sim.launched == 0 then
		for _ = 1, Config.initialCops do
			sim.launched += 1
			spawnBehind(sim, target, layout)
		end
	end
	sim.spawnTimer += dt
	while sim.spawnTimer >= Config.spawnInterval do
		sim.spawnTimer -= Config.spawnInterval
		sim.launched += 1
		spawnBehind(sim, target, layout)
	end
	if sim.time >= Config.thresholds.blockade then
		sim.blockadeTimer += dt
		if sim.blockadeTimer >= Config.blockadeEvery then
			sim.blockadeTimer = 0
			spawnBlockade(sim, target, layout)
		end
	end
	if sim.time >= Config.thresholds.spikes then
		sim.spikeTimer += dt
		if sim.spikeTimer >= Config.spikesEvery then
			sim.spikeTimer = 0
			dropSpikes(sim, target, layout)
		end
	end
	trim(sim, target)
end

-- Punto hacia el que manejar siguiendo las calles.
local function navigate(
	cop: Cop,
	goalX: number,
	goalZ: number,
	layout: CityLayout.Layout
): (number, number)
	local half = layout.roadWidth / 2
	local roadX = CityLayout.nearestRoadX(layout, cop.x)
	local roadZ = CityLayout.nearestRoadZ(layout, cop.z)
	local onColumn = math.abs(cop.x - roadX) < half
	local onRow = math.abs(cop.z - roadZ) < half
	local goalColumn = CityLayout.nearestRoadX(layout, goalX)
	local goalRow = CityLayout.nearestRoadZ(layout, goalZ)
	-- Misma calle que el objetivo: derecho.
	if onColumn and math.abs(goalX - roadX) < half then
		return goalX, goalZ
	end
	if onRow and math.abs(goalZ - roadZ) < half then
		return goalX, goalZ
	end
	if onColumn and onRow then
		if math.abs(goalX - cop.x) > math.abs(goalZ - cop.z) then
			return goalColumn, roadZ
		end
		return roadX, goalRow
	end
	if onColumn then
		return roadX, goalRow
	end
	if onRow then
		return goalColumn, roadZ
	end
	-- En una manzana abierta: directo.
	return goalX, goalZ
end

local function angleDelta(from: number, to: number): number
	return (to - from + math.pi) % (math.pi * 2) - math.pi
end

local function steer(sim: Sim, cop: Cop, target: Target, layout: CityLayout.Layout, dt: number)
	local dx, dz = target.x - cop.x, target.z - cop.z
	local distance = math.sqrt(dx * dx + dz * dz)
	if cop.holding then
		cop.holding = distance > 45
		return
	end
	local goalX, goalZ = target.x, target.z
	if cop.kind == "interceptor" or cop.kind == "swat" then
		local lead = math.min(1.4, distance / math.max(1, PoliceSim.speedFor(sim, cop.kind)))
		goalX += target.vx * lead
		goalZ += target.vz * lead
	end
	if distance > 55 then
		goalX, goalZ = navigate(cop, goalX, goalZ, layout)
	end
	local wanted = math.atan2(-(goalX - cop.x), -(goalZ - cop.z))
	local turn = Config.kinds[cop.kind].turnRate
		* (if distance > Config.fullSimDistance then 3 else 1)
	cop.heading += math.clamp(angleDelta(cop.heading, wanted), -turn * dt, turn * dt)
	local top = PoliceSim.speedFor(sim, cop.kind)
	-- Los que están muy atrás aprietan para que la horda no se pierda.
	if distance > 190 then
		top *= 1.35
	end
	cop.speed += math.clamp(top - cop.speed, -90 * dt, 45 * dt)
end

local function separate(near: { Cop })
	local cell = Config.separationRadius
	local grid: { [number]: { Cop } } = {}
	for _, cop in near do
		local gx, gz = math.floor(cop.x / cell), math.floor(cop.z / cell)
		for ox = -1, 1 do
			for oz = -1, 1 do
				local bucket: { Cop } = grid[(gx + ox) * 4096 + gz + oz] or ({} :: { Cop })
				for _, other in bucket do
					local dx, dz = cop.x - other.x, cop.z - other.z
					local squared = dx * dx + dz * dz
					if squared < cell * cell and squared > 0.001 then
						local distance = math.sqrt(squared)
						local push = (cell - distance) / 2 / distance
						cop.x += dx * push
						cop.z += dz * push
						other.x -= dx * push
						other.z -= dz * push
					end
				end
			end
		end
		local key = gx * 4096 + gz
		local bucket = grid[key]
		if not bucket then
			bucket = {}
			grid[key] = bucket
		end
		table.insert(bucket :: { Cop }, cop)
	end
end

local function move(
	sim: Sim,
	cop: Cop,
	target: Target,
	layout: CityLayout.Layout,
	dt: number
): boolean
	if cop.stun > 0 then
		cop.stun -= dt
		cop.speed *= 1 - math.min(1, 3 * dt)
	else
		steer(sim, cop, target, layout, dt)
	end
	if not cop.holding then
		cop.x -= math.sin(cop.heading) * cop.speed * dt
		cop.z -= math.cos(cop.heading) * cop.speed * dt
	end
	local dx, dz = target.x - cop.x, target.z - cop.z
	if dx * dx + dz * dz > Config.fullSimDistance ^ 2 then
		return true
	end
	local x, z, nx, nz = CityLayout.collide(layout, cop.x, cop.z, Config.kinds[cop.kind].radius)
	cop.x, cop.z = x, z
	if nx ~= 0 or nz ~= 0 then
		local into = -(-math.sin(cop.heading) * nx - math.cos(cop.heading) * nz) * cop.speed
		if into > 55 then
			cop.stun = 0.6
			cop.speed *= 0.3
			-- Algunos quedan destrozados contra la pared.
			return sim.rng.number() > 0.02
		end
	end
	return true
end

local function touchPlayer(cop: Cop, target: Target, events: { Event })
	local dx, dz = cop.x - target.x, cop.z - target.z
	local distance = math.sqrt(dx * dx + dz * dz)
	local reach = Config.kinds[cop.kind].radius + RunConfig.carRadius
	if distance < reach and not target.airborne then
		local nx, nz = dx / math.max(distance, 0.1), dz / math.max(distance, 0.1)
		cop.x = target.x + nx * reach
		cop.z = target.z + nz * reach
		cop.close = false
		if cop.cooldown <= 0 then
			cop.cooldown = Config.hitCooldown
			cop.stun = Config.stunSeconds
			table.insert(
				events,
				{ kind = "hit", damage = Config.kinds[cop.kind].damage, x = cop.x, z = cop.z }
			)
		end
		return
	end
	if distance < Config.nearMissRadius then
		if cop.cooldown <= 0 then
			cop.close = true
		end
	elseif cop.close and distance > Config.nearMissRadius + 5 then
		cop.close = false
		if target.vx * target.vx + target.vz * target.vz > NEAR_MISS_SPEED ^ 2 then
			table.insert(events, { kind = "nearMiss" })
		end
	end
end

local function updateSpikes(sim: Sim, target: Target, events: { Event }, dt: number)
	for index = #sim.spikes, 1, -1 do
		local spike = sim.spikes[index]
		spike.life -= dt
		local touching = not target.airborne
			and (spike.x - target.x) ^ 2 + (spike.z - target.z) ^ 2 < SPIKE_RADIUS ^ 2
		if touching then
			table.insert(events, { kind = "spikeHit", damage = Config.spikeDamage })
		end
		if touching or spike.life <= 0 then
			table.remove(sim.spikes, index)
		end
	end
end

function PoliceSim.step(sim: Sim, target: Target, layout: CityLayout.Layout, dt: number): { Event }
	local events: { Event } = {}
	sim.time += dt
	schedule(sim, target, layout, dt)
	local near: { Cop } = {}
	for index = #sim.cops, 1, -1 do
		local cop = sim.cops[index]
		cop.cooldown = math.max(0, cop.cooldown - dt)
		local alive = move(sim, cop, target, layout, dt)
		local squared = (cop.x - target.x) ^ 2 + (cop.z - target.z) ^ 2
		if not alive then
			table.insert(events, { kind = "wrecked", x = cop.x, z = cop.z })
			table.remove(sim.cops, index)
			sim.evaded += 1
		elseif squared > Config.recycleDistance ^ 2 then
			table.remove(sim.cops, index)
			sim.evaded += 1
			spawnBehind(sim, target, layout)
		elseif squared < Config.fullSimDistance ^ 2 then
			table.insert(near, cop)
		end
	end
	separate(near)
	for _, cop in near do
		touchPlayer(cop, target, events)
	end
	updateSpikes(sim, target, events, dt)
	return events
end

function PoliceSim.countWithin(sim: Sim, x: number, z: number, radius: number): number
	local total = 0
	for _, cop in sim.cops do
		if (cop.x - x) ^ 2 + (cop.z - z) ^ 2 < radius * radius then
			total += 1
		end
	end
	return total
end

-- Despeja alrededor del jugador (al usar Continue).
function PoliceSim.clearAround(sim: Sim, x: number, z: number, radius: number)
	for index = #sim.cops, 1, -1 do
		local cop = sim.cops[index]
		if (cop.x - x) ^ 2 + (cop.z - z) ^ 2 < radius * radius then
			table.remove(sim.cops, index)
		end
	end
	table.clear(sim.spikes)
end

return PoliceSim
