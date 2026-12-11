--!strict
-- Cámara alta detrás del auto: se ve la avenida adelante y la horda pisando atrás.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarMotion = require(Shared.logic.CarMotion)
local CrashScene = require(script.Parent.Parent.view.CrashScene)
local RunController = require(script.Parent.RunController)
local WorldController = require(script.Parent.WorldController)

local BASE_FOV = 70

local CameraController = {}

CameraController.name = "CameraController"

local shake = 0
local side = 0
local crashed: Vector3? = nil
local crashTime = 0
local fov = BASE_FOV
local scripted = false
local random = Random.new()

local function offset(): Vector3
	return Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
		* shake
end

local function chase(camera: Camera, motion: CarMotion.State, dt: number)
	-- Sigue el costado con un poco de retraso: se siente el volantazo.
	side += (motion.x * 0.72 - side) * math.min(1, dt * 7)
	local height = motion.y * 0.5
	local position = WorldController.toWorld(side, 23 + height, motion.d - 37)
	local target = WorldController.toWorld(motion.x * 0.85, 1 + height, motion.d + 9)
	local goal = BASE_FOV
		+ math.clamp(motion.speed - 70, 0, 100) * 0.2
		+ (if motion.boosting or (motion.powers.turbo or 0) > 0 then 12 else 0)
	fov += (goal - fov) * math.min(1, dt * 5)
	camera.FieldOfView = fov
	camera.CFrame = CFrame.lookAt(position + offset(), target)
end

-- Al caer, la cámara pasa adelante y mira hacia atrás: se ve todo el mar de luces.
local function reveal(camera: Camera, focus: Vector3, dt: number)
	crashTime += dt
	local t = math.min(1, crashTime / 1.4)
	local eased = 1 - (1 - t) ^ 3
	local from = focus + Vector3.new(0, 19, 33)
	-- Siempre sobre el asfalto: a los costados hay palmeras y carteles.
	local road = WorldController.origin.X
	local to = Vector3.new(road + (if focus.X > road then -8 else 8), focus.Y + 24, focus.Z - 34)
	camera.FieldOfView = 62
	camera.CFrame =
		CFrame.lookAt(from:Lerp(to, eased) + offset(), focus + Vector3.new(0, 2, 22 * eased))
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
	local motion = RunController.motion()
	if phase == "driving" and motion then
		crashed = nil
		chase(camera, motion, dt)
		return
	end
	CrashScene.update(dt)
	if crashed then
		reveal(camera, crashed, dt)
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
			side = motion.x * 0.72
		elseif phase == "down" and motion then
			crashed = WorldController.toWorld(motion.x, 0, motion.d)
			crashTime = 0
		end
	end)
end

function CameraController.start()
	RunService:BindToRenderStep("ChaseCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController
