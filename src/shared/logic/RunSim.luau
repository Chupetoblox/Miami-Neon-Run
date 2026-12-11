--!strict
--[[
	Reglas de una run, del lado del server: vida, ventaja sobre la policía, plata,
	combo y Continue. Recibe las posiciones ya validadas y devuelve los eventos que el
	cliente muestra.
]]

local PowerUps = require("../config/PowerUps")
local Config = require("../config/Run")
local TrackConfig = require("../config/Track")
local CarMotion = require("./CarMotion")
local Contact = require("./Contact")
local Economy = require("./Economy")
local Powers = require("./Powers")
local TrackLayout = require("./TrackLayout")
local TrackValidator = require("./TrackValidator")

export type Status = "running" | "down" | "over"
export type Reason = "wrecked" | "busted" | "quit" | "cheat"

export type Event = {
	kind: "crash" | "spike" | "cash" | "nearMiss" | "jump" | "power" | "down",
	amount: number?,
	label: string?,
}

export type Run = {
	layout: TrackLayout.Layout,
	stats: Economy.Stats,
	-- Multiplicador de zona, evento y boost.
	multiplier: number,
	track: TrackValidator.Track,
	status: Status,
	reason: Reason?,
	seconds: number,
	health: number,
	gap: number,
	cops: number,
	-- Patrulleros que se estrellaron contra obstáculos que esquivaste.
	evaded: number,
	cash: number,
	combo: number,
	comboTimer: number,
	invulnerable: number,
	lastReport: number,
	usedContinue: boolean,
	nearMisses: number,
	driftSeconds: number,
	jumps: number,
	powers: Powers.Active,
	-- Margen para aceptar la velocidad del turbo aunque los relojes no coincidan.
	turboGrace: number,
	-- Obstáculos ya chocados y premios ya cobrados.
	touched: { [number]: boolean },
	taken: { [number]: boolean },
	events: { Event },
}

local RunSim = {}

local SILENT_SECONDS = 2
local DRIFT_SIDE_SPEED = 24

function RunSim.new(seed: number, stats: Economy.Stats, multiplier: number, now: number): Run
	return {
		layout = TrackLayout.new(seed),
		stats = stats,
		multiplier = multiplier,
		track = TrackValidator.new(CarMotion.new().x, now),
		status = "running",
		reason = nil,
		seconds = 0,
		health = stats.armor,
		gap = Config.gapMax,
		cops = Config.initialCops,
		evaded = 0,
		cash = 0,
		combo = 0,
		comboTimer = 0,
		invulnerable = 0,
		lastReport = now,
		usedContinue = false,
		nearMisses = 0,
		driftSeconds = 0,
		jumps = 0,
		powers = {},
		turboGrace = 0,
		touched = {},
		taken = {},
		events = {},
	}
end

function RunSim.comboMultiplier(combo: number): number
	return math.min(Config.comboMax, 1 + combo * Config.comboStep)
end

function RunSim.helicopter(run: Run): boolean
	return run.seconds >= Config.helicopterSeconds
end

local function emit(run: Run, event: Event)
	table.insert(run.events, event)
end

-- Plata por una hazaña: aplica combo y multiplicadores.
local function award(run: Run, base: number, label: string)
	local amount = base
		* RunSim.comboMultiplier(run.combo)
		* run.stats.cashMultiplier
		* run.multiplier
	run.cash += amount
	emit(run, { kind = "cash", amount = math.floor(amount), label = label })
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

local function hit(run: Run, obstacle: TrackLayout.Obstacle)
	if run.invulnerable > 0 or run.seconds < Config.graceSeconds or Powers.immune(run.powers) then
		return
	end
	local info = TrackConfig.obstacles[obstacle.kind]
	local dealt = info.damage * run.stats.damageTaken
	run.health = math.max(0, run.health - dealt)
	run.gap = math.max(0, run.gap - info.gapLoss)
	run.invulnerable = Config.invulnerableSeconds
	run.combo = 0
	emit(run, { kind = if obstacle.kind == "spikes" then "spike" else "crash", amount = dealt })
	if run.health <= 0 then
		goDown(run, "wrecked")
	elseif run.gap <= 0 then
		goDown(run, "busted")
	end
end

local function checkObstacles(run: Run, sweep: Contact.Sweep)
	if run.track.airborne then
		return
	end
	for _, obstacle in Contact.obstacles(run.layout, sweep) do
		if run.status == "running" and not run.touched[obstacle.id] then
			run.touched[obstacle.id] = true
			hit(run, obstacle)
		end
	end
end

local function checkPassed(run: Run, sweep: Contact.Sweep)
	for _, entry in Contact.passed(run.layout, sweep) do
		if not run.touched[entry.obstacle.id] then
			run.evaded += 1
			local close = entry.clearance >= 0 and entry.clearance < Config.nearMissClearance
			if close and not run.track.airborne then
				run.nearMisses += 1
				addCombo(run)
				emit(run, { kind = "nearMiss" })
				award(run, Config.nearMissCash * run.stats.nearMissMultiplier, "NEAR MISS")
			end
		end
	end
end

local function activate(run: Run, kind: string)
	Powers.grant(run.powers, kind)
	if kind == "turbo" then
		run.turboGrace = PowerUps.list.turbo.seconds + 2
	end
	emit(run, { kind = "power", label = kind })
end

local function checkPickups(run: Run, sweep: Contact.Sweep)
	local magnet = Powers.magnet(run.powers, run.stats.magnet)
	for _, pickup in Contact.pickups(run.layout, sweep, magnet) do
		if not run.taken[pickup.id] then
			run.taken[pickup.id] = true
			if pickup.kind ~= "cash" then
				addCombo(run)
			end
			if Powers.isPower(pickup.kind) then
				activate(run, pickup.kind)
			else
				award(run, pickup.value, pickup.kind)
			end
		end
	end
end

function RunSim.report(run: Run, report: TrackValidator.Report, now: number)
	if run.status ~= "running" then
		return
	end
	local from = run.track.d
	-- El nitro permite ir más rápido que el tope.
	local boost = if run.turboGrace > 0
		then math.max(PowerUps.turboSpeed, CarMotion.nitroSpeedMultiplier)
		else CarMotion.nitroSpeedMultiplier
	local maxSpeed = CarMotion.topSpeed(run.stats) * boost
	local wasAirborne = run.track.airborne
	local sweep = { x = report.x, from = from, to = math.max(from, report.d) }
	if Contact.ramp(run.layout, sweep) then
		run.track.rampTime = now
	end
	if not TrackValidator.accept(run.track, report, maxSpeed, now) then
		if TrackValidator.cheating(run.track) then
			run.status = "over"
			run.reason = "cheat"
		end
		return
	end
	run.lastReport = now
	sweep.to = run.track.d
	if run.track.airborne and not wasAirborne then
		run.jumps += 1
		addCombo(run)
		emit(run, { kind = "jump" })
		award(run, Config.jumpCash, "BIG AIR")
	end
	checkObstacles(run, sweep)
	checkPassed(run, sweep)
	checkPickups(run, sweep)
end

local function updateGap(run: Run, dt: number)
	local recovery = math.max(
		Config.gapRecoveryMin,
		Config.gapRecoveryStart - run.seconds * Config.gapRecoveryDecay
	)
	if RunSim.helicopter(run) then
		recovery *= Config.helicopterRecoveryFactor
	end
	local cruise = CarMotion.cruise(run.stats, run.track.d)
	local pace = (run.track.speed - cruise * 0.85) * Config.gapPerSpeed
	-- Al arrancar el auto todavía está acelerando.
	if run.seconds < Config.graceSeconds then
		pace = math.max(0, pace)
	end
	if Powers.has(run.powers, "turbo") then
		recovery += PowerUps.turboGapPerSecond
	end
	run.gap = math.clamp(run.gap + (pace + recovery) * dt, 0, Config.gapMax)
	if run.gap <= 0 then
		goDown(run, "busted")
	end
end

local function drift(run: Run, previousX: number, dt: number)
	if math.abs(run.track.x - previousX) / dt > DRIFT_SIDE_SPEED then
		run.driftSeconds += dt
		run.cash += Config.driftCashPerSecond * run.stats.driftMultiplier * run.stats.cashMultiplier * run.multiplier * dt
	end
end

local lastX: { [Run]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Avanza la run. Devuelve los eventos acumulados desde el paso anterior.
function RunSim.step(run: Run, dt: number, now: number): { Event }
	if run.status == "running" then
		run.seconds += dt
		run.cops = Config.initialCops + math.floor(run.seconds / Config.copInterval)
		run.invulnerable = math.max(0, run.invulnerable - dt)
		run.turboGrace = math.max(0, run.turboGrace - dt)
		Powers.tick(run.powers, dt)
		run.comboTimer -= dt
		if run.comboTimer <= 0 then
			run.combo = 0
		end
		-- Si el cliente deja de reportar, el auto cuenta como detenido.
		if now - run.lastReport > SILENT_SECONDS then
			run.track.speed, run.track.airborne = 0, false
		end
		run.cash += (Config.cashPerSecond + run.seconds * Config.cashPerSecondGrowth) * run.stats.cashMultiplier * run.multiplier * dt
		drift(run, lastX[run] or run.track.x, dt)
		lastX[run] = run.track.x
		updateGap(run, dt)
		TrackLayout.forget(run.layout, run.track.d)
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
	run.gap = Config.gapMax
	table.clear(run.powers)
	run.invulnerable = Config.reviveInvulnerableSeconds
	run.lastReport = now
	run.track.time = now
	return true
end

return RunSim
