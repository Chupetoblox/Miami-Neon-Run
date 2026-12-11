--!strict
-- Cámara en tercera persona: se aleja y abre el ángulo con la velocidad, y tiembla al chocar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarMotion = require(Shared.logic.CarMotion)
local CityBuilder = require(script.Parent.Parent.view.CityBuilder)
local CrashScene = require(script.Parent.Parent.view.CrashScene)
local RunController = require(script.Parent.RunController)

local BASE_FOV = 70

local CameraController = {}

CameraController.name = "CameraController"

local shake = 0
local heading = 0
local fov = BASE_FOV
local scripted = false
local random = Random.new()

local function chase(camera: Camera, motion: CarMotion.State, dt: number)
	local speed = CarMotion.speed(motion)
	-- La cámara sigue la orientación con un poco de retraso: se siente el derrape.
	heading += ((motion.heading - heading + math.pi) % (math.pi * 2) - math.pi) * math.min(
		1,
		dt * 6
	)
	local forward = Vector3.new(-math.sin(heading), 0, -math.cos(heading))
	local car = CityBuilder.origin + Vector3.new(motion.x, motion.y * 0.6, motion.z)
	local distance = 21 + math.min(speed, 160) * 0.045
	local position = car - forward * distance + Vector3.new(0, 10.5, 0)
	local goal = BASE_FOV
		+ math.clamp(speed - 40, 0, 120) * 0.17
		+ (if motion.boosting then 9 else 0)
	fov += (goal - fov) * math.min(1, dt * 5)
	camera.FieldOfView = fov
	local offset = Vector3.new(
		random:NextNumber(-1, 1),
		random:NextNumber(-1, 1),
		random:NextNumber(-1, 1)
	) * shake
	camera.CFrame = CFrame.lookAt(position + offset, car + forward * 11 + Vector3.new(0, 2.5, 0))
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local phase = RunController.phase()
	if phase == "hub" then
		if scripted then
			scripted = false
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = BASE_FOV
		end
		return
	end
	if phase == "loading" then
		return
	end
	scripted = true
	camera.CameraType = Enum.CameraType.Scriptable
	shake *= math.exp(-dt * 7)
	local crash = CrashScene.update(dt)
	if crash then
		camera.FieldOfView = 58
		camera.CFrame = crash
		return
	end
	local motion = RunController.motion()
	if motion and phase == "driving" then
		chase(camera, motion, dt)
	end
end

function CameraController.shake(strength: number)
	shake = math.max(shake, strength)
end

function CameraController.init()
	RunController.happened.connect(function(event)
		if event.kind == "crash" then
			CameraController.shake(1.1)
		elseif event.kind == "spike" then
			CameraController.shake(0.8)
		end
	end)
	RunController.phaseChanged.connect(function(phase)
		local motion = RunController.motion()
		if phase == "driving" and motion then
			heading = motion.heading
		end
	end)
end

function CameraController.start()
	RunService:BindToRenderStep("ChaseCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController
