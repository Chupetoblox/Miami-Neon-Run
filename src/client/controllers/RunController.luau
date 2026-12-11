--!strict
--[[
	La run del lado del cliente: maneja el auto localmente (sin lag), le reporta la
	posición al server y reacciona a lo que el server decide.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared.art.CarBuilder)
local RunConfig = require(Shared.config.Run)
local CarMotion = require(Shared.logic.CarMotion)
local Contact = require(Shared.logic.Contact)
local Powers = require(Shared.logic.Powers)
local RunSim = require(Shared.logic.RunSim)
local TrackLayout = require(Shared.logic.TrackLayout)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Signal = require(Shared.util.Signal)
local ClientNet = require(script.Parent.Parent.net.ClientNet)
local CarEffects = require(script.Parent.Parent.view.CarEffects)
local CrashScene = require(script.Parent.Parent.view.CrashScene)
local EventController = require(script.Parent.EventController)
local InputController = require(script.Parent.InputController)
local PoliceController = require(script.Parent.PoliceController)
local ProfileController = require(script.Parent.ProfileController)
local WorldController = require(script.Parent.WorldController)

export type Phase = "hub" | "loading" | "driving" | "down" | "results"

type Car = {
	model: Model,
	effects: CarEffects.Effects,
	motion: CarMotion.State,
	layout: TrackLayout.Layout,
	specs: CarMotion.Specs,
	magnet: number,
	-- Obstáculos ya chocados.
	touched: { [number]: boolean },
}

local STEP = 1 / 60

local RunController = {}

RunController.name = "RunController"
RunController.phaseChanged = Signal.new() :: Signal.Signal<Phase>
RunController.stateChanged = Signal.new() :: Signal.Signal<Payloads.RunState>
RunController.happened = Signal.new() :: Signal.Signal<RunSim.Event>
RunController.downed = Signal.new() :: Signal.Signal<Payloads.RunDown>
RunController.ended = Signal.new() :: Signal.Signal<Payloads.RunEnded>
RunController.jumped = Signal.new() :: Signal.Signal<boolean>
RunController.boosted = Signal.new() :: Signal.Signal<boolean>

local phase: Phase = "hub"
local car: Car? = nil
local pending = 0
local reportTimer = 0
local wasBoosting = false

local function setPhase(value: Phase)
	if phase ~= value then
		phase = value
		RunController.phaseChanged.fire(value)
	end
end

function RunController.phase(): Phase
	return phase
end

function RunController.motion(): CarMotion.State?
	return if car then car.motion else nil
end

local function destroyCar()
	CrashScene.stop()
	if car then
		car.model:Destroy()
		car = nil
	end
end

local function pose(current: Car): CFrame
	local motion = current.motion
	local pitch = if motion.airborne then math.clamp(motion.vy * 0.008, -0.3, 0.3) else 0
	-- Se cruza un poco hacia donde dobla; más si derrapa.
	local yaw = -motion.vx * (if motion.drifting then 0.008 else 0.0035)
	return CFrame.new(WorldController.toWorld(motion.x, motion.y, motion.d))
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(pitch, 0, motion.vx * 0.0016)
end

local function spawnCar(info: Payloads.RunStarted, layout: TrackLayout.Layout)
	local profile = ProfileController.get()
	local equipped: { [string]: string } = if profile then profile.data.equipped else {}
	local model = CarBuilder.build(info.carId, {
		skin = equipped.skin,
		underglow = equipped.underglow,
		trail = equipped.trail,
	})
	local current: Car = {
		model = model,
		effects = CarEffects.attach(model),
		motion = CarMotion.new(),
		layout = layout,
		specs = info.stats,
		magnet = info.stats.magnet,
		touched = {},
	}
	car = current
	model:PivotTo(pose(current))
	model.Parent = Workspace
	PoliceController.setFocus(current.motion.x, current.motion.d)
end

local function begin(info: Payloads.RunStarted)
	destroyCar()
	PoliceController.clear()
	setPhase("loading")
	local layout = WorldController.begin(info.zoneId, info.seed)
	spawnCar(info, layout)
	PoliceController.begin(RunConfig.initialCops)
	pending, reportTimer = 0, 0
	InputController.setDriving(true)
	setPhase("driving")
end

-- Rampas, choques y premios: el cliente reacciona al instante y el server decide.
local function touch(current: Car, sweep: Contact.Sweep)
	local motion = current.motion
	if not motion.airborne and Contact.ramp(current.layout, sweep) then
		CarMotion.jump(motion)
		RunController.jumped.fire(true)
	end
	if not motion.airborne then
		for _, obstacle in Contact.obstacles(current.layout, sweep) do
			if not current.touched[obstacle.id] then
				current.touched[obstacle.id] = true
				if Powers.immune(motion.powers) then
					continue
				end
				CarMotion.crash(motion)
				if obstacle.kind ~= "spikes" then
					-- Rebota hacia el costado libre.
					motion.vx = if motion.x >= obstacle.x then 30 else -30
				end
			end
		end
	end
	local magnet = Powers.magnet(motion.powers, current.magnet)
	for _, pickup in WorldController.collect(sweep, magnet) do
		if Powers.isPower(pickup.kind) then
			Powers.grant(motion.powers, pickup.kind)
		end
	end
end

local function physics(current: Car, input: CarMotion.Input)
	local motion = current.motion
	local from = motion.d
	CarMotion.step(motion, input, current.specs, EventController.get().grip, STEP)
	touch(current, { x = motion.x, from = from, to = motion.d })
end

local function report(motion: CarMotion.State)
	ClientNet.send(Remotes.report, {
		x = motion.x,
		d = motion.d,
		airborne = motion.airborne,
	})
end

local function drive(dt: number)
	local current = car
	if not current or phase ~= "driving" then
		return
	end
	local input = InputController.read()
	pending = math.min(pending + dt, 0.1)
	while pending >= STEP do
		pending -= STEP
		physics(current, input)
	end
	local motion = current.motion
	current.model:PivotTo(pose(current))
	current.effects.update(motion)
	PoliceController.setFocus(motion.x, motion.d)
	WorldController.update(motion.d)
	WorldController.spin(os.clock())
	if motion.boosting and not wasBoosting then
		RunController.boosted.fire(true)
	end
	wasBoosting = motion.boosting
	reportTimer += dt
	if reportTimer >= 1 / RunConfig.reportRate then
		reportTimer = 0
		report(motion)
	end
end

local function react(event: RunSim.Event)
	RunController.happened.fire(event)
end

local function goDown(info: Payloads.RunDown)
	local current = car
	if not current then
		return
	end
	InputController.setDriving(false)
	local motion = current.motion
	current.effects.update(CarMotion.new())
	PoliceController.setCaught(true)
	setPhase("down")
	CrashScene.play(current.model, Vector3.new(motion.vx, 0, -motion.speed * 0.6))
	RunController.downed.fire(info)
end

local function revive()
	local current = car
	if not current then
		return
	end
	CrashScene.stop()
	current.motion.vx, current.motion.vy, current.motion.y = 0, 0, 0
	current.motion.speed, current.motion.slowed = 0, 0
	table.clear(current.motion.powers)
	PoliceController.setCaught(false)
	current.motion.airborne = false
	current.motion.nitro = 1
	current.model:PivotTo(pose(current))
	InputController.setDriving(true)
	setPhase("driving")
end

local function finish(summary: Payloads.RunEnded)
	InputController.setDriving(false)
	setPhase("results")
	RunController.ended.fire(summary)
end

function RunController.play()
	ClientNet.send(Remotes.startRun)
end

function RunController.quit()
	if phase == "driving" then
		ClientNet.send(Remotes.quitRun)
	end
end

function RunController.backToGarage()
	destroyCar()
	PoliceController.clear()
	WorldController.clear()
	InputController.setDriving(false)
	setPhase("hub")
end

function RunController.init()
	ClientNet.listen(Remotes.runStarted, begin)
	ClientNet.listen(Remotes.runState, function(state: Payloads.RunState)
		RunController.stateChanged.fire(state)
	end)
	ClientNet.listen(Remotes.runEvents, function(events: { RunSim.Event })
		for _, event in events do
			react(event)
		end
	end)
	ClientNet.listen(Remotes.runDown, goDown)
	ClientNet.listen(Remotes.runRevived, revive)
	ClientNet.listen(Remotes.runEnded, finish)
end

function RunController.start()
	RunService:BindToRenderStep("Drive", Enum.RenderPriority.Camera.Value - 1, drive)
	local preloaded = false
	ProfileController.changed.connect(function(profile)
		if not preloaded then
			preloaded = true
			WorldController.preload(profile.data.selectedZone)
		end
	end)
end

return RunController
