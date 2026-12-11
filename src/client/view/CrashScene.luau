--!strict
--[[
	Choque final en cámara lenta: el auto da una vuelta y el conductor sale volando
	como muñeco de trapo (puntos unidos por varillas, integrados a mano para poder
	frenar el tiempo).
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.art.Parts)

local CrashScene = {}

local SLOW_MOTION = 0.32
local GRAVITY = Vector3.new(0, -75, 0)

type Point = { position: Vector3, previous: Vector3 }
type Stick = { a: number, b: number, length: number, part: BasePart, thickness: number }

type Scene = {
	car: Model,
	start: CFrame,
	velocity: Vector3,
	travelled: Vector3,
	height: number,
	lift: number,
	spin: number,
	points: { Point },
	sticks: { Stick },
	head: BasePart,
	folder: Folder,
	elapsed: number,
}

local scene: Scene? = nil

local SKIN = Color3.fromRGB(255, 204, 160)
local SHIRT = Color3.fromRGB(255, 80, 160)
local PANTS = Color3.fromRGB(60, 80, 190)

-- 1 cabeza, 2 pecho, 3 cadera, 4-5 manos, 6-7 pies.
local SKELETON = {
	{ a = 1, b = 2, thickness = 0.8, color = SKIN },
	{ a = 2, b = 3, thickness = 1.6, color = SHIRT },
	{ a = 2, b = 4, thickness = 0.6, color = SHIRT },
	{ a = 2, b = 5, thickness = 0.6, color = SHIRT },
	{ a = 3, b = 6, thickness = 0.75, color = PANTS },
	{ a = 3, b = 7, thickness = 0.75, color = PANTS },
}
local POSE = {
	Vector3.new(0, 3.4, 0),
	Vector3.new(0, 2.2, 0),
	Vector3.new(0, 0, 0),
	Vector3.new(-1.9, 1.2, 0),
	Vector3.new(1.9, 1.2, 0),
	Vector3.new(-0.8, -2.6, 0),
	Vector3.new(0.8, -2.6, 0),
}

local function sparks(parent: BasePart)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 60, 150))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.9, 0)
	emitter.Lifetime = NumberRange.new(0.4, 1.1)
	emitter.Speed = NumberRange.new(20, 55)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = GRAVITY
	emitter.TimeScale = SLOW_MOTION
	emitter.Rate = 0
	emitter.Parent = parent
	emitter:Emit(90)
end

local function buildDriver(
	start: CFrame,
	velocity: Vector3,
	folder: Folder
): ({ Point }, { Stick }, BasePart)
	local seat = start.Position + Vector3.new(0, 5, 0)
	local launch = velocity * 0.75 + Vector3.new(0, 38, 0)
	local points: { Point } = {}
	for index, offset in POSE do
		local position = seat + start:VectorToWorldSpace(offset)
		-- Cada punto sale con un poco de diferencia para que gire en el aire.
		local twist =
			Vector3.new(math.sin(index * 2.1) * 6, math.cos(index * 1.3) * 6, math.sin(index) * 6)
		table.insert(points, { position = position, previous = position - (launch + twist) / 60 })
	end
	local sticks: { Stick } = {}
	for _, bone in SKELETON do
		local part: BasePart =
			Parts.block(folder, { size = Vector3.one, cframe = start, color = bone.color })
		table.insert(sticks, {
			a = bone.a,
			b = bone.b,
			length = (POSE[bone.a] - POSE[bone.b]).Magnitude,
			part = part,
			thickness = bone.thickness,
		})
	end
	local head = Parts.block(folder, {
		size = Vector3.one * 1.7,
		cframe = start,
		color = SKIN,
		shape = Enum.PartType.Ball,
	})
	return points, sticks, head
end

function CrashScene.stop()
	if scene then
		scene.folder:Destroy()
		scene = nil
	end
end

function CrashScene.play(car: Model, velocity: Vector3)
	CrashScene.stop()
	local start = car:GetPivot()
	local folder = Instance.new("Folder")
	folder.Name = "Crash"
	folder.Parent = Workspace
	local flat = if velocity.Magnitude < 25 then start.LookVector * 25 else velocity
	local points, sticks, head = buildDriver(start, flat, folder)
	local root = car.PrimaryPart
	if root then
		sparks(root)
	end
	scene = {
		car = car,
		start = start,
		velocity = flat * 0.4,
		travelled = Vector3.zero,
		height = 0,
		lift = 26,
		spin = 0,
		points = points,
		sticks = sticks,
		head = head,
		folder = folder,
		elapsed = 0,
	}
end

local function moveCar(current: Scene, dt: number)
	current.lift += GRAVITY.Y * dt
	current.height = math.max(0, current.height + current.lift * dt)
	local flying = current.height > 0
	if flying then
		current.spin += dt * 5.5
	end
	current.velocity *= 1 - math.min(1, (if flying then 0.4 else 3) * dt)
	current.travelled += current.velocity * dt
	local rotation = current.start.Rotation * CFrame.Angles(0, current.spin * 0.6, current.spin)
	if current.car.Parent then
		local position = current.start.Position
			+ current.travelled
			+ Vector3.new(0, current.height, 0)
		current.car:PivotTo(CFrame.new(position) * rotation)
	end
end

local function moveDriver(current: Scene, dt: number)
	local floor = current.start.Position.Y + 0.6
	for _, point in current.points do
		local velocity = (point.position - point.previous) * 0.995
		point.previous = point.position
		point.position += velocity + GRAVITY * dt * dt
		if point.position.Y < floor then
			point.position = Vector3.new(point.position.X, floor, point.position.Z)
			point.previous = point.previous:Lerp(point.position, 0.35)
		end
	end
	for _ = 1, 3 do
		for _, stick in current.sticks do
			local a, b = current.points[stick.a], current.points[stick.b]
			local delta = b.position - a.position
			local length = math.max(delta.Magnitude, 0.001)
			local fix = delta * (0.5 * (length - stick.length) / length)
			a.position += fix
			b.position -= fix
		end
	end
	for _, stick in current.sticks do
		local a, b = current.points[stick.a].position, current.points[stick.b].position
		local length = math.max((b - a).Magnitude, 0.1)
		stick.part.Size = Vector3.new(stick.thickness, stick.thickness, length)
		stick.part.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	current.head.Position = current.points[1].position
end

-- Avanza la escena y devuelve dónde tiene que estar la cámara.
function CrashScene.update(dt: number): CFrame?
	local current = scene
	if not current then
		return nil
	end
	local slow = math.min(dt, 1 / 30) * SLOW_MOTION * (if current.elapsed > 1.4 then 0.5 else 1)
	current.elapsed += slow
	moveCar(current, slow)
	moveDriver(current, slow)
	local focus = current.points[2].position:Lerp(current.car:GetPivot().Position, 0.45)
	local angle = current.elapsed * 0.9 + 0.7
	local offset =
		current.start:VectorToWorldSpace(Vector3.new(math.sin(angle) * 22, 9, math.cos(angle) * 22))
	return CFrame.lookAt(focus + offset, focus)
end

return CrashScene
