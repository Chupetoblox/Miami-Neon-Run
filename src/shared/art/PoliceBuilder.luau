--!strict
--[[
	Patrulleros en dos niveles de detalle. Las barras de luces se llaman "LightA" y
	"LightB" para poder hacerlas titilar.
]]

local Parts = require("./Parts")

local PoliceBuilder = {}

local WHITE = Color3.fromRGB(232, 236, 255)
local BLACK = Color3.fromRGB(20, 20, 30)
local ARMOR = Color3.fromRGB(34, 40, 62)
local RED = Color3.fromRGB(255, 30, 60)
local BLUE = Color3.fromRGB(40, 90, 255)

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
)
	local part = Parts.block(model, {
		size = size,
		cframe = CFrame.new(at),
		color = color,
		material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		reflectance = if neon then 0 else 0.12,
		name = name,
	})
	Parts.attach(base, part)
end

local function lightBar(base: Part, model: Model, height: number, width: number)
	add(
		base,
		model,
		Vector3.new(width, 0.7, 1.1),
		Vector3.new(-width / 2, height, 0),
		RED,
		true,
		"LightA"
	)
	add(
		base,
		model,
		Vector3.new(width, 0.7, 1.1),
		Vector3.new(width / 2, height, 0),
		BLUE,
		true,
		"LightB"
	)
end

local function detailedCar(base: Part, model: Model, blocker: boolean)
	add(
		base,
		model,
		Vector3.new(5.4, 1.5, 10.4),
		Vector3.new(0, 1.7, 0),
		if blocker then WHITE else BLACK
	)
	add(
		base,
		model,
		Vector3.new(5.5, 1.3, 3.4),
		Vector3.new(0, 1.8, 0.2),
		if blocker then BLACK else WHITE
	)
	add(
		base,
		model,
		Vector3.new(4.4, 1.4, 4.2),
		Vector3.new(0, 3.1, 0.5),
		Color3.fromRGB(30, 34, 66)
	)
	add(base, model, Vector3.new(4.6, 0.25, 3.2), Vector3.new(0, 3.9, 0.5), WHITE)
	for _, x in { -2.5, 2.5 } do
		for _, z in { -3.3, 3.3 } do
			add(base, model, Vector3.new(1.1, 2, 2), Vector3.new(x, 1, z), BLACK)
		end
	end
	add(
		base,
		model,
		Vector3.new(3.8, 0.35, 0.2),
		Vector3.new(0, 1.9, -5.25),
		Color3.fromRGB(255, 244, 200),
		true
	)
	add(base, model, Vector3.new(4.2, 0.4, 0.2), Vector3.new(0, 1.9, 5.25), RED, true)
	lightBar(base, model, 4.4, 1.9)
end

local function detailedVan(base: Part, model: Model)
	add(base, model, Vector3.new(7, 4.6, 13), Vector3.new(0, 3.9, 0.6), ARMOR)
	add(base, model, Vector3.new(7, 2.6, 3.2), Vector3.new(0, 2.9, -7.2), ARMOR)
	add(
		base,
		model,
		Vector3.new(6.4, 1.4, 0.3),
		Vector3.new(0, 4.6, -6),
		Color3.fromRGB(90, 140, 220)
	)
	add(base, model, Vector3.new(7.2, 0.7, 11), Vector3.new(0, 3, 0.6), WHITE)
	for _, x in { -3.4, 3.4 } do
		for _, z in { -6, 1, 5.5 } do
			add(base, model, Vector3.new(1.3, 2.8, 2.8), Vector3.new(x, 1.4, z), BLACK)
		end
	end
	lightBar(base, model, 6.6, 2.8)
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
		Vector3.new(if big then 7 else 5.4, if big then 4.6 else 2.4, if big then 14 else 10),
		Vector3.new(0, if big then 3 else 1.8, 0),
		if big then ARMOR else WHITE
	)
	lightBar(base, model, if big then 6 else 3.6, if big then 3 else 2.4)
	return model
end

return PoliceBuilder
