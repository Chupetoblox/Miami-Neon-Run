--!strict
--[[
	Patrulleros en dos niveles de detalle: carrocería azul noche con puertas blancas y
	barra de luces grande. Las luces se llaman "LightA" y "LightB" para titilar.
]]

local Parts = require("./Parts")

local PoliceBuilder = {}

local WHITE = Color3.fromRGB(190, 215, 255)
local NAVY = Color3.fromRGB(22, 28, 66)
local BLACK = Color3.fromRGB(10, 10, 18)
local GLASS = Color3.fromRGB(70, 120, 190)
local ARMOR = Color3.fromRGB(38, 50, 90)
local RED = Color3.fromRGB(255, 30, 60)
local BLUE = Color3.fromRGB(40, 90, 255)
local HEADLIGHT = Color3.fromRGB(255, 250, 215)

local function root(model: Model): Part
	local part = Parts.block(model, {
		size = Vector3.new(1, 1, 1),
		cframe = CFrame.new(),
		color = BLACK,
		transparency = 1,
		name = "Root",
	})
	model.PrimaryPart = part
	return part
end

local function add(
	base: Part,
	model: Model,
	size: Vector3,
	at: Vector3,
	color: Color3,
	neon: boolean?,
	name: string?
): Part
	local part = Parts.block(model, {
		size = size,
		cframe = CFrame.new(at),
		color = color,
		material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		reflectance = if neon then 0 else 0.08,
		name = name,
	})
	Parts.attach(base, part)
	return part
end

local function wedge(base: Part, model: Model, size: Vector3, at: CFrame, color: Color3)
	Parts.attach(
		base,
		Parts.wedge(model, { size = size, cframe = at, color = color, reflectance = 0.2 })
	)
end

local function lightBar(base: Part, model: Model, height: number, width: number)
	add(base, model, Vector3.new(width * 2 + 0.4, 0.3, 1.5), Vector3.new(0, height - 0.4, 0), BLACK)
	for _, side in { { -1, RED, "LightA" }, { 1, BLUE, "LightB" } } :: { { any } } do
		add(
			base,
			model,
			Vector3.new(width, 0.9, 1.2),
			Vector3.new(side[1] * width / 2, height, 0),
			side[2],
			true,
			side[3]
		)
	end
end

local function wheels(base: Part, model: Model, x: number, size: number, rows: { number })
	for _, side in { -1, 1 } do
		for _, z in rows do
			local tire = Parts.block(model, {
				size = Vector3.new(1.2, size, size),
				cframe = CFrame.new(side * x, size / 2, z),
				color = BLACK,
				shape = Enum.PartType.Cylinder,
			})
			Parts.attach(base, tire)
			add(
				base,
				model,
				Vector3.new(0.2, size * 0.4, size * 0.4),
				Vector3.new(side * (x + 0.6), size / 2, z),
				WHITE
			)
		end
	end
end

local function detailedCar(base: Part, model: Model, blocker: boolean)
	local body = if blocker then WHITE else NAVY
	local door = if blocker then NAVY else WHITE
	add(base, model, Vector3.new(5.4, 1.4, 8.6), Vector3.new(0, 1.75, 0.4), body)
	wedge(base, model, Vector3.new(5.4, 1.4, 1.8), CFrame.new(0, 1.75, -4.8), body)
	for _, x in { -2.75, 2.75 } do
		add(base, model, Vector3.new(0.12, 1.2, 3.8), Vector3.new(x, 1.85, 0.5), door)
		add(base, model, Vector3.new(0.5, 0.5, 6), Vector3.new(x, 1, 0.2), BLACK)
	end
	-- Habitáculo con parabrisas y luneta inclinados.
	add(base, model, Vector3.new(4.4, 1.5, 2.8), Vector3.new(0, 3.2, 0.8), GLASS)
	wedge(base, model, Vector3.new(4.4, 1.5, 1.6), CFrame.new(0, 3.2, -1.4), GLASS)
	wedge(
		base,
		model,
		Vector3.new(4.4, 1.5, 1.2),
		CFrame.new(0, 3.2, 2.8) * CFrame.Angles(0, math.pi, 0),
		GLASS
	)
	add(base, model, Vector3.new(4.6, 0.3, 3), Vector3.new(0, 4.05, 0.8), door)
	wheels(base, model, 2.5, 2.1, { -3.2, 3.2 })
	for _, x in { -1.8, 1.8 } do
		add(base, model, Vector3.new(1.2, 0.45, 0.2), Vector3.new(x, 1.8, -5.7), HEADLIGHT, true)
		add(base, model, Vector3.new(1.4, 0.45, 0.2), Vector3.new(x, 2, 4.75), RED, true)
	end
	add(base, model, Vector3.new(4.2, 1, 0.5), Vector3.new(0, 1.4, -5.75), BLACK)
	lightBar(base, model, 4.75, 2.1)
end

local function detailedVan(base: Part, model: Model)
	add(base, model, Vector3.new(7, 4.6, 11), Vector3.new(0, 3.9, 1.4), ARMOR)
	add(base, model, Vector3.new(7, 2.8, 3), Vector3.new(0, 3, -5.6), ARMOR)
	wedge(base, model, Vector3.new(7, 1.8, 3), CFrame.new(0, 5.3, -5.6), GLASS)
	add(base, model, Vector3.new(7.2, 0.9, 11.2), Vector3.new(0, 3.2, 1.4), WHITE)
	add(base, model, Vector3.new(7.3, 0.25, 11.3), Vector3.new(0, 4.1, 1.4), BLUE, true)
	wheels(base, model, 3.4, 2.8, { -5, 1.4, 5 })
	for _, x in { -2.4, 2.4 } do
		add(base, model, Vector3.new(1.4, 0.6, 0.2), Vector3.new(x, 2.8, -7.15), HEADLIGHT, true)
		add(base, model, Vector3.new(0.9, 0.9, 0.2), Vector3.new(x, 2.6, 6.95), RED, true)
	end
	lightBar(base, model, 6.7, 2.8)
end

function PoliceBuilder.detailed(kind: string): Model
	local model = Instance.new("Model")
	model.Name = kind
	local base = root(model)
	if kind == "swat" then
		detailedVan(base, model)
	else
		detailedCar(base, model, kind == "blocker")
	end
	return model
end

-- De lejos alcanza con el bulto y las dos luces: son las que arman el "mar".
function PoliceBuilder.simple(kind: string): Model
	local model = Instance.new("Model")
	model.Name = kind
	local base = root(model)
	local big = kind == "swat"
	add(
		base,
		model,
		Vector3.new(if big then 7 else 5.4, if big then 4.6 else 2.2, if big then 14 else 10),
		Vector3.new(0, if big then 3 else 1.7, 0),
		if big then ARMOR else NAVY
	)
	add(
		base,
		model,
		Vector3.new(4.6, 0.8, 3.6),
		Vector3.new(0, if big then 5.7 else 3.2, 0.4),
		WHITE
	)
	lightBar(base, model, if big then 6.8 else 4.2, if big then 3 else 2.4)
	return model
end

return PoliceBuilder
