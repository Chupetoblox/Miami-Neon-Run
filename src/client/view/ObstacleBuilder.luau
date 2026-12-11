--!strict
-- Modelos de lo que aparece en la avenida: obstáculos, rampas y premios.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared.art.CarBuilder)
local Parts = require(Shared.art.Parts)
local PoliceBuilder = require(Shared.art.PoliceBuilder)
local Cars = require(Shared.config.Cars)
local PowerUps = require(Shared.config.PowerUps)
local TrackConfig = require(Shared.config.Track)

local ObstacleBuilder = {}

local rgb = Color3.fromRGB

local WHITE = rgb(238, 238, 250)
local ORANGE = rgb(255, 128, 30)
local DARK = rgb(24, 20, 36)
local TAIL = rgb(255, 40, 70)

local function piece(
	model: Model,
	base: CFrame,
	size: Vector3,
	offset: Vector3,
	color: Color3,
	neon: boolean?
): Part
	return Parts.block(model, {
		size = size,
		cframe = base * CFrame.new(offset),
		color = color,
		material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
	})
end

-- Autos de otros conductores: usan las carrocerías del juego.
local function traffic(model: Model, base: CFrame, seed: number)
	local car = Cars.list[seed % 5 + 1]
	local other = CarBuilder.build(car.id, {})
	other:PivotTo(base)
	other.Parent = model
end

local function barrier(model: Model, base: CFrame)
	piece(model, base, Vector3.new(9.6, 1.2, 2.6), Vector3.new(0, 0.6, 0), WHITE)
	piece(model, base, Vector3.new(9.4, 2, 1.4), Vector3.new(0, 2.2, 0), WHITE)
	for x = -3.6, 3.6, 2.4 do
		piece(model, base, Vector3.new(1.2, 2.1, 1.5), Vector3.new(x, 2.2, 0), ORANGE, true)
	end
	for _, x in { -4.2, 4.2 } do
		local lamp =
			piece(model, base, Vector3.new(0.9, 0.9, 0.9), Vector3.new(x, 3.7, 0), ORANGE, true)
		Parts.light(lamp, ORANGE, 14, 2)
	end
end

local function truck(model: Model, base: CFrame, seed: number)
	local colors = { rgb(255, 80, 150), rgb(60, 200, 220), rgb(150, 90, 240), rgb(255, 170, 50) }
	local paint = colors[seed % #colors + 1]
	piece(model, base, Vector3.new(8, 8.4, 18), Vector3.new(0, 6.4, 3.4), WHITE)
	piece(model, base, Vector3.new(8.2, 1.6, 18.1), Vector3.new(0, 5.2, 3.4), paint, true)
	piece(model, base, Vector3.new(7.8, 6.4, 6.4), Vector3.new(0, 4.8, -9.6), paint)
	piece(model, base, Vector3.new(7, 2.4, 0.2), Vector3.new(0, 6.2, -12.9), DARK)
	piece(model, base, Vector3.new(7.4, 1.2, 24), Vector3.new(0, 1.9, 0), DARK)
	for _, x in { -3.4, 3.4 } do
		for _, z in { -9.6, 5, 9.4 } do
			Parts.block(model, {
				size = Vector3.new(1.4, 3, 3),
				cframe = base * CFrame.new(x, 1.5, z),
				color = DARK,
				shape = Enum.PartType.Cylinder,
			})
		end
		piece(model, base, Vector3.new(1.4, 0.7, 0.2), Vector3.new(x * 0.8, 2.8, 12.5), TAIL, true)
		piece(model, base, Vector3.new(0.3, 8.4, 0.2), Vector3.new(x * 1.15, 6.4, 12.5), TAIL, true)
	end
end

-- Un patrullero cruzado con conos a los costados.
local function roadblock(model: Model, base: CFrame)
	local car = PoliceBuilder.detailed("blocker")
	car:PivotTo(base * CFrame.Angles(0, math.pi / 2, 0))
	car.Parent = model
	for _, x in { -5.4, 5.4 } do
		piece(model, base, Vector3.new(1.4, 0.3, 1.4), Vector3.new(x, 0.15, 3.4), DARK)
		piece(model, base, Vector3.new(0.7, 2.2, 0.7), Vector3.new(x, 1.3, 3.4), ORANGE, true)
	end
end

local function spikes(model: Model, base: CFrame)
	piece(model, base, Vector3.new(10.8, 0.35, 3.6), Vector3.new(0, 0.2, 0), DARK)
	for x = -4.8, 4.8, 1.2 do
		piece(
			model,
			base,
			Vector3.new(0.35, 1.5, 0.35),
			Vector3.new(x, 1, 0),
			rgb(255, 200, 40),
			true
		)
	end
	for _, z in { -1.9, 1.9 } do
		piece(model, base, Vector3.new(10.8, 0.2, 0.3), Vector3.new(0, 0.45, z), TAIL, true)
	end
end

function ObstacleBuilder.obstacle(kind: string, at: CFrame, seed: number): Model
	local model = Instance.new("Model")
	model.Name = kind
	if kind == "traffic" then
		traffic(model, at, seed)
	elseif kind == "barrier" then
		barrier(model, at)
	elseif kind == "truck" then
		truck(model, at, seed)
	elseif kind == "roadblock" then
		roadblock(model, at)
	else
		spikes(model, at)
	end
	return model
end

function ObstacleBuilder.ramp(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "ramp"
	local width = TrackConfig.rampHalfWidth * 2
	local length = TrackConfig.rampHalfLength * 2
	local cyan = rgb(60, 235, 255)
	-- La cuña sube en el sentido de avance (-Z).
	Parts.wedge(model, {
		size = Vector3.new(width, 3, length),
		cframe = at * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, math.pi, 0),
		color = rgb(96, 70, 160),
	})
	local slope = math.atan2(3, length)
	for step = -1, 1 do
		Parts.neon(
			model,
			Vector3.new(width - 2, 0.15, 0.9),
			at * CFrame.new(0, 1.62 - step * 0.9, step * 3) * CFrame.Angles(slope, 0, 0),
			cyan
		)
	end
	for _, side in { -1, 1 } do
		Parts.neon(
			model,
			Vector3.new(0.4, 0.4, length),
			at * CFrame.new(side * width / 2, 0.3, 0),
			cyan
		)
	end
	return model
end

local PICKUP_COLORS: { [string]: Color3 } = {
	cash = rgb(255, 214, 50),
	bag = rgb(80, 255, 140),
	case = rgb(70, 230, 255),
}

-- Esfera grande con halo y el nombre arriba: tiene que verse desde lejos.
local function powerUp(info: PowerUps.PowerUp, position: Vector3): Part
	local color = Parts.rgb(info.color)
	local holder = Instance.new("Folder")
	local body = Parts.block(holder, {
		size = Vector3.one * 4.2,
		cframe = CFrame.new(position + Vector3.new(0, 0.8, 0)),
		color = color,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		name = "Body",
	})
	Parts.light(body, color, 26, 4)
	local halo = Instance.new("SelectionSphere")
	halo.Adornee = body
	halo.Color3 = Color3.new(1, 1, 1)
	halo.SurfaceColor3 = color
	halo.SurfaceTransparency = 0.75
	halo.Parent = body
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(11, 3)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.4, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 420
	gui.Parent = body
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.Text = info.name
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeColor3 = color:Lerp(Color3.new(), 0.5)
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.Parent = gui
	return body
end

-- La parte principal se llama "Body" y es la que gira.
function ObstacleBuilder.pickup(kind: string, position: Vector3): Part
	local info = PowerUps.list[kind]
	if info then
		return powerUp(info, position)
	end
	local color = PICKUP_COLORS[kind]
	local size = if kind == "cash"
		then Vector3.new(0.5, 2.6, 2.6)
		elseif kind == "bag" then Vector3.new(3.2, 3.2, 3.2)
		else Vector3.new(4.4, 3, 1.4)
	local body = Parts.block(Instance.new("Folder"), {
		size = size,
		cframe = CFrame.new(position),
		color = color,
		material = Enum.Material.Neon,
		shape = if kind == "cash"
			then Enum.PartType.Cylinder
			elseif kind == "bag" then Enum.PartType.Ball
			else nil,
		name = "Body",
	})
	if kind ~= "cash" then
		Parts.light(body, color, 16, 3)
	end
	return body
end

return ObstacleBuilder
