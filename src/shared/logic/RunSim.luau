--!strict
--[[
	Reglas de una run, del lado del server: vida, plata, combo, bloqueo y Continue.
	Recibe las posiciones ya validadas y devuelve los eventos que el cliente muestra.
]]

local Config = require("../config/Run")
local PoliceConfig = require("../config/Police")
local CityLayout = require("./CityLayout")
local Economy = require("./Economy")
local PoliceSim = require("./PoliceSim")
local Rng = require("./Rng")
local TrackValidator = require("./TrackValidator")

export type Status = "running" | "down" | "over"
export type Reason = "wrecked" | "busted" | "quit" | "cheat"

export type Pickup = { id: number, kind: string, value: number, x: number, z: number }

export type Event = {
	kind: "hit" | "cash" | "nearMiss" | "jump" | "spike" | "wreck" | "crash" | "down",
	amount: number?,
	x: number?,
	z: number?,
	label: string?,
}

export type Run = {
	layout: CityLayout.Layout,
	stats: Economy.Stats,
	-- Multiplicador de zona, evento y boost.
	multiplier: number,
	police: PoliceSim.Sim,
	track: TrackValidator.Track,
	rng: Rng.Rng,
	status: Status,
	reason: Reason?,
	seconds: number,
	health: number,
	cash: number,
	combo: number,
	comboTimer: number,
	invulnerable: number,
	bustedTimer: number,
	hazardTimer: number,
	jumpTimer: number,
	lastReport: number,
	lastSpeed: number,
	usedContinue: boolean,
	nearMisses: number,
	driftSeconds: number,
	jumps: number,
	pickups: { Pickup },
	nextPickupId: number,
	events: { Event },
}

local RunSim = {}

local SILENT_SECONDS = 2

function RunSim.new(
	layout: CityLayout.Layout,
	stats: Economy.Stats,
	multiplier: number,
	seed: number,
	now: number
): Run
	local x, z, heading = CityLayout.spawnPoint(layout)
	return {
		layout = layout,
		stats = stats,
		multiplier = multiplier,
		police = PoliceSim.new(seed),
		track = TrackValidator.new(x, z, heading, now),
		rng = Rng.new(seed + 1),
		status = "running",
		reason = nil,
		seconds = 0,
		health = stats.armor,
		cash = 0,
		combo = 0,
		comboTimer = 0,
		invulnerable = 0,
		bustedTimer = 0,
		hazardTimer = 0,
		jumpTimer = 0,
		lastReport = now,
		lastSpeed = 0,
		usedContinue = false,
		nearMisses = 0,
		driftSeconds = 0,
		jumps = 0,
		pickups = {},
		nextPickupId = 1,
		events = {},
	}
end

function RunSim.comboMultiplier(combo: number): number
	return math.min(Config.comboMax, 1 + combo * Config.comboStep)
end

local function emit(run: Run, event: Event)
	table.insert(run.events, event)
end

-- Plata por una hazaña: aplica combo y multiplicadores.
local function award(run: Run, base: number, label: string, x: number?, z: number?)
	local amount = base
		* RunSim.comboMultiplier(run.combo)
		* run.stats.cashMultiplier
		* run.multiplier
	run.cash += amount
	emit(run, { kind = "cash", amount = math.floor(amount), label = label, x = x, z = z })
end

local function addCombo(run: Run)
	run.combo += 1
	run.comboTimer = Config.comboTimeout
end

local function goDown(run: Run, reason: Reason)
	run.status = "down"
	run.reason = reason
	emit(run, { kind = "down", label = reason })
end

local function damage(run: Run, amount: number)
	if run.status ~= "running" or run.invulnerable > 0 or run.seconds < Config.graceSeconds then
		return
	end
	local dealt = amount * run.stats.damageTaken
	run.health = math.max(0, run.health - dealt)
	run.invulnerable = Config.invulnerableSeconds
	run.combo = 0
	emit(run, { kind = "hit", amount = dealt })
	if run.health <= 0 then
		goDown(run, "wrecked")
	end
end

-- Estrellarse se detecta por una frenada brusca pegado a una pared.
local function checkCrash(run: Run, speed: number)
	local lost = run.lastSpeed - speed
	run.lastSpeed = speed
	if lost < 25 or speed + lost < Config.wallDamageSpeed then
		return
	end
	local track = run.track
	local _, _, nx, nz = CityLayout.collide(run.layout, track.x, track.z, Config.carRadius + 5)
	if nx ~= 0 or nz ~= 0 then
		emit(run, { kind = "crash" })
		damage(run, (speed + lost) * Config.wallDamagePerSpeed)
	end
end

function RunSim.report(run: Run, report: TrackValidator.Report, now: number)
	if run.status ~= "running" then
		return
	end
	-- El nitro permite ir más rápido que el tope y las bajadas un poco más.
	local maxSpeed = run.stats.topSpeed * 1.6
	local wasAirborne = run.track.airborne
	if not TrackValidator.accept(run.track, report, maxSpeed, run.layout, now) then
		if TrackValidator.cheating(run.track) then
			run.status = "over"
			run.reason = "cheat"
		end
		return
	end
	run.lastReport = now
	checkCrash(run, math.sqrt(run.track.vx ^ 2 + run.track.vz ^ 2))
	if run.track.airborne and not wasAirborne and run.jumpTimer <= 0 then
		run.jumpTimer = 2
		run.jumps += 1
		addCombo(run)
		emit(run, { kind = "jump" })
		award(run, Config.jumpCash, "BIG AIR")
	end
end

local function spawnPickup(run: Run)
	local angle = run.rng.range(0, math.pi * 2)
	local distance = run.rng.range(50, Config.pickupSpawnRadius)
	local layout = run.layout
	local x = math.clamp(run.track.x + math.cos(angle) * distance, -layout.half, layout.half)
	local z = math.clamp(run.track.z + math.sin(angle) * distance, -layout.half, layout.half)
	if run.rng.number() < 0.5 then
		x = CityLayout.nearestRoadX(layout, x) + run.rng.range(-12, 12)
	else
		z = CityLayout.nearestRoadZ(layout, z) + run.rng.range(-12, 12)
	end
	local total = 0
	for _, option in Config.pickups do
		total += option.weight
	end
	local roll = run.rng.range(0, total)
	for _, option in Config.pickups do
		roll -= option.weight
		if roll <= 0 then
			table.insert(run.pickups, {
				id = run.nextPickupId,
				kind = option.kind,
				value = option.value,
				x = x,
				z = z,
			})
			run.nextPickupId += 1
			return
		end
	end
end

local function updatePickups(run: Run)
	local track = run.track
	for index = #run.pickups, 1, -1 do
		local pickup = run.pickups[index]
		local squared = (pickup.x - track.x) ^ 2 + (pickup.z - track.z) ^ 2
		if squared < run.stats.magnet ^ 2 then
			table.remove(run.pickups, index)
			addCombo(run)
			award(run, pickup.value, pickup.kind, pickup.x, pickup.z)
		elseif squared > Config.pickupDespawnRadius ^ 2 then
			table.remove(run.pickups, index)
		end
	end
	local missing = Config.pickupCount - #run.pickups
	for _ = 1, math.min(missing, 4) do
		spawnPickup(run)
	end
end

local function updateDrift(run: Run, speed: number, dt: number)
	if speed < 35 or run.track.airborne then
		return
	end
	local fx, fz = -math.sin(run.track.heading), -math.cos(run.track.heading)
	local alignment = (run.track.vx * fx + run.track.vz * fz) / speed
	if alignment < 0.96 and alignment > 0.4 then
		run.driftSeconds += dt
		run.cash += Config.driftCashPerSecond * run.stats.driftMultiplier * run.stats.cashMultiplier * run.multiplier * dt
	end
end

local function updateHazards(run: Run)
	if run.hazardTimer > 0 or run.track.airborne then
		return
	end
	for _, hazard in run.layout.hazards do
		local reach = hazard.radius + Config.carRadius
		if (hazard.x - run.track.x) ^ 2 + (hazard.z - run.track.z) ^ 2 < reach ^ 2 then
			run.hazardTimer = Config.hazardCooldown
			emit(run, { kind = "crash" })
			damage(run, Config.hazardDamage)
			return
		end
	end
end

local function applyPolice(run: Run, events: { PoliceSim.Event })
	for _, event in events do
		if event.kind == "hit" then
			emit(run, { kind = "crash", x = event.x, z = event.z })
			damage(run, event.damage)
		elseif event.kind == "spikeHit" then
			emit(run, { kind = "spike" })
			damage(run, event.damage)
		elseif event.kind == "nearMiss" then
			run.nearMisses += 1
			addCombo(run)
			emit(run, { kind = "nearMiss" })
			award(run, Config.nearMissCash * run.stats.nearMissMultiplier, "NEAR MISS")
		else
			emit(run, { kind = "wreck", x = event.x, z = event.z })
		end
	end
end

local function updateBusted(run: Run, speed: number, dt: number)
	local trapped = speed < PoliceConfig.bustedSpeed
		and run.seconds > Config.graceSeconds
		and PoliceSim.countWithin(
				run.police,
				run.track.x,
				run.track.z,
				PoliceConfig.bustedRadius
			)
			>= PoliceConfig.bustedCount
	run.bustedTimer = if trapped
		then run.bustedTimer + dt
		else math.max(0, run.bustedTimer - dt * 2)
	if run.status == "running" and run.bustedTimer >= PoliceConfig.bustedSeconds then
		goDown(run, "busted")
	end
end

-- Avanza la run. Devuelve los eventos acumulados desde el paso anterior.
function RunSim.step(run: Run, dt: number, now: number): { Event }
	if run.status == "running" then
		run.seconds += dt
		run.invulnerable = math.max(0, run.invulnerable - dt)
		run.hazardTimer = math.max(0, run.hazardTimer - dt)
		run.jumpTimer = math.max(0, run.jumpTimer - dt)
		run.comboTimer -= dt
		if run.comboTimer <= 0 then
			run.combo = 0
		end
		local track = run.track
		-- Si el cliente deja de reportar, el auto cuenta como detenido.
		if now - run.lastReport > SILENT_SECONDS then
			track.vx, track.vz, track.airborne = 0, 0, false
		end
		local speed = math.sqrt(track.vx ^ 2 + track.vz ^ 2)
		run.cash += (Config.cashPerSecond + run.seconds * Config.cashPerSecondGrowth) * run.stats.cashMultiplier * run.multiplier * dt
		applyPolice(run, PoliceSim.step(run.police, track, run.layout, dt))
		updatePickups(run)
		updateDrift(run, speed, dt)
		updateHazards(run)
		updateBusted(run, speed, dt)
	end
	local events = run.events
	run.events = {}
	return events
end

-- Un solo Continue por run.
function RunSim.revive(run: Run, now: number): boolean
	if run.status ~= "down" or run.usedContinue then
		return false
	end
	run.usedContinue = true
	run.status = "running"
	run.reason = nil
	run.health = run.stats.armor
	run.invulnerable = Config.reviveInvulnerableSeconds
	run.bustedTimer = 0
	run.lastReport = now
	run.track.time = now
	PoliceSim.clearAround(run.police, run.track.x, run.track.z, Config.reviveClearRadius)
	return true
end

return RunSim
