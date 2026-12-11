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
local PoliceConfig = require(Shared.config.Police)
local RunConfig = require(Shared.config.Run)
local CarMotion = require(Shared.logic.CarMotion)
local CityLayout = require(Shared.logic.CityLayout)
local RunSim = require(Shared.logic.RunSim)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Signal = require(Shared.util.Signal)
local ClientNet = require(script.Parent.Parent.net.ClientNet)
local CarEffects = require(script.Parent.Parent.view.CarEffects)
local CityBuilder = require(script.Parent.Parent.view.CityBuilder)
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
	layout: CityLayout.Layout,
	specs: CarMotion.Specs,
	-- Inclinación visual al doblar.
	lean: number,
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
	local pitch = if motion.airborne then math.clamp(motion.vy * 0.008, -0.35, 0.35) else 0
	return CFrame.new(CityBuilder.origin + Vector3.new(motion.x, motion.y, motion.z))
		* CFrame.Angles(0, motion.heading, 0)
		* CFrame.Angles(pitch, 0, current.lean)
end

local function spawnCar(info: Payloads.RunStarted, layout: CityLayout.Layout)
	local profile = ProfileController.get()
	local equipped: { [string]: string } = if profile then profile.data.equipped else {}
	local model = CarBuilder.build(info.carId, {
		skin = equipped.skin,
		underglow = equipped.underglow,
		trail = equipped.trail,
	})
	local x, z, heading = CityLayout.spawnPoint(layout)
	local current: Car = {
		model = model,
		effects = CarEffects.attach(model),
		motion = CarMotion.new(x, z, heading),
		layout = layout,
		specs = info.stats,
		lean = 0,
	}
	car = current
	model:PivotTo(pose(current))
	model.Parent = Workspace
	PoliceController.setFocus(model:GetPivot().Position)
end

local function begin(info: Payloads.RunStarted)
	destroyCar()
	PoliceController.clear()
	setPhase("loading")
	local layout = WorldController.show(info.zoneId)
	spawnCar(info, layout)
	PoliceController.begin()
	pending, reportTimer = 0, 0
	InputController.setDriving(true)
	setPhase("driving")
end

local function physics(current: Car, input: CarMotion.Input)
	local motion = current.motion
	local grip = EventController.get().grip
	local result = CarMotion.step(motion, input, current.specs, grip, current.layout, STEP)
	if result.jumped then
		RunController.jumped.fire(true)
	end
	if not motion.airborne then
		local x, z, nx, nz = PoliceController.resolve(motion.x, motion.z, RunConfig.carRadius)
		motion.x, motion.z = x, z
		local into = -(motion.vx * nx + motion.vz * nz)
		if into > 0 then
			motion.vx += nx * into
			motion.vz += nz * into
		end
	end
end

local function report(motion: CarMotion.State)
	ClientNet.send(Remotes.report, {
		x = motion.x,
		z = motion.z,
		heading = motion.heading,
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
	local lean = input.steer * math.clamp(CarMotion.speed(motion) / 90, 0, 1) * 0.07
	current.lean += (lean - current.lean) * math.min(1, dt * 8)
	local frame = pose(current)
	current.model:PivotTo(frame)
	current.effects.update(motion)
	PoliceController.setFocus(frame.Position)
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
	local current = car
	if current and phase == "driving" then
		local motion = current.motion
		if event.kind == "crash" and event.x and event.z then
			local dx, dz = motion.x - event.x, motion.z - event.z
			local length = math.max(0.1, math.sqrt(dx * dx + dz * dz))
			CarMotion.knock(motion, dx / length, dz / length, 22)
		elseif event.kind == "spike" then
			motion.slowed = PoliceConfig.spikeSlowSeconds
		end
	end
	RunController.happened.fire(event)
end

local function goDown(info: Payloads.RunDown)
	local current = car
	if not current then
		return
	end
	InputController.setDriving(false)
	local motion = current.motion
	current.effects.update(CarMotion.new(0, 0, 0))
	setPhase("down")
	CrashScene.play(current.model, Vector3.new(motion.vx, 0, motion.vz))
	RunController.downed.fire(info)
end

local function revive()
	local current = car
	if not current then
		return
	end
	CrashScene.stop()
	current.motion.vx, current.motion.vz, current.motion.y = 0, 0, 0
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
