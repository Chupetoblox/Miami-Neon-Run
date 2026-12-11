--!strict
--[[
	Autos low-poly originales armados con partes. El frente mira a -Z y la raíz
	(invisible) queda a la altura del piso.
]]

local Cars = require("../config/Cars")
local Cosmetics = require("../config/Cosmetics")
local Parts = require("./Parts")

local CarBuilder = {}

type Shape = {
	length: number,
	width: number,
	body: number,
	cabinLength: number,
	cabinHeight: number,
	-- Posición del habitáculo: positivo es hacia atrás.
	cabinOffset: number,
	wheel: number,
	spoiler: number,
	scoop: boolean,
}

local SHAPES: { [string]: Shape } = {
	sedan = {
		length = 11,
		width = 5.6,
		body = 1.5,
		cabinLength = 5,
		cabinHeight = 1.7,
		cabinOffset = 0.4,
		wheel = 2.1,
		spoiler = 0,
		scoop = false,
	},
	hatch = {
		length = 9.4,
		width = 5.4,
		body = 1.6,
		cabinLength = 5.2,
		cabinHeight = 2,
		cabinOffset = 1.2,
		wheel = 2,
		spoiler = 0.3,
		scoop = false,
	},
	muscle = {
		length = 12,
		width = 6.2,
		body = 1.6,
		cabinLength = 4.4,
		cabinHeight = 1.4,
		cabinOffset = 1.4,
		wheel = 2.4,
		spoiler = 0.7,
		scoop = true,
	},
	coupe = {
		length = 11,
		width = 5.8,
		body = 1.35,
		cabinLength = 4.4,
		cabinHeight = 1.4,
		cabinOffset = 0.9,
		wheel = 2.2,
		spoiler = 0.5,
		scoop = false,
	},
	sport = {
		length = 11.2,
		width = 6,
		body = 1.2,
		cabinLength = 4.2,
		cabinHeight = 1.3,
		cabinOffset = 0.5,
		wheel = 2.3,
		spoiler = 1.1,
		scoop = false,
	},
	super = {
		length = 11.4,
		width = 6.4,
		body = 1.05,
		cabinLength = 4.2,
		cabinHeight = 1.15,
		cabinOffset = -0.2,
		wheel = 2.35,
		spoiler = 1.3,
		scoop = true,
	},
	hyper = {
		length = 12.2,
		width = 6.6,
		body = 0.95,
		cabinLength = 4.4,
		cabinHeight = 1.05,
		cabinOffset = -0.4,
		wheel = 2.4,
		spoiler = 1.6,
		scoop = true,
	},
	truck = {
		length = 11.8,
		width = 6.8,
		body = 2.2,
		cabinLength = 4.6,
		cabinHeight = 2,
		cabinOffset = -0.6,
		wheel = 3.2,
		spoiler = 0.4,
		scoop = true,
	},
}

export type Look = {
	skin: string?,
	underglow: string?,
	trail: string?,
}

local GLASS = Color3.fromRGB(24, 20, 52)
local TIRE = Color3.fromRGB(18, 16, 24)

local function paintOf(car: Cars.Car, look: Look): (Color3, Color3)
	local skin = look.skin and Cosmetics.get(look.skin)
	if skin then
		return Parts.rgb(skin.color), Parts.rgb(skin.accent or skin.color)
	end
	return Parts.rgb(car.color), Color3.fromRGB(255, 255, 255)
end

local function newModel(name: string): (Model, Part)
	local model = Instance.new("Model")
	model.Name = name
	local root = Parts.block(model, {
		size = Vector3.new(1, 1, 1),
		cframe = CFrame.new(),
		color = Color3.new(),
		transparency = 1,
		name = "Root",
	})
	model.PrimaryPart = root
	return model, root
end

local function welded(root: Part, part: BasePart): BasePart
	Parts.attach(root, part)
	return part
end

local function wheels(model: Model, root: Part, shape: Shape, accent: Color3)
	local x = shape.width / 2 - 0.25
	local z = shape.length / 2 - shape.wheel * 0.9
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local center = CFrame.new(sx * x, shape.wheel / 2, sz * z)
			welded(
				root,
				Parts.block(model, {
					size = Vector3.new(1.3, shape.wheel, shape.wheel),
					cframe = center,
					color = TIRE,
					shape = Enum.PartType.Cylinder,
					name = "Wheel",
				})
			)
			welded(
				root,
				Parts.block(model, {
					size = Vector3.new(0.12, shape.wheel * 0.5, shape.wheel * 0.5),
					cframe = center * CFrame.new(sx * 0.68, 0, 0),
					color = accent,
					material = Enum.Material.Neon,
					shape = Enum.PartType.Cylinder,
				})
			)
		end
	end
end

local function chassis(model: Model, root: Part, shape: Shape, paint: Color3, accent: Color3)
	local base = shape.wheel * 0.45
	local bodyY = base + shape.body / 2
	local function box(size: Vector3, at: CFrame, color: Color3, reflectance: number?)
		welded(
			root,
			Parts.block(model, {
				size = size,
				cframe = at,
				color = color,
				reflectance = reflectance or 0.18,
				shadow = true,
			})
		)
	end
	box(
		Vector3.new(shape.width - 0.5, shape.body, shape.length - 2),
		CFrame.new(0, bodyY, 0),
		paint
	)
	-- Trompa y cola en cuña.
	welded(
		root,
		Parts.wedge(model, {
			size = Vector3.new(shape.width - 0.5, shape.body, 1.6),
			cframe = CFrame.new(0, bodyY, -(shape.length / 2 - 0.2)),
			color = paint,
			reflectance = 0.18,
		})
	)
	box(
		Vector3.new(shape.width - 0.8, shape.body * 0.8, 1),
		CFrame.new(0, bodyY, shape.length / 2 - 0.5),
		paint
	)
	-- Zócalos y franja central.
	for _, sx in { -1, 1 } do
		box(
			Vector3.new(0.35, 0.5, shape.length - 4.4),
			CFrame.new(sx * (shape.width / 2 - 0.15), base + 0.2, 0),
			TIRE,
			0
		)
		welded(
			root,
			Parts.neon(
				model,
				Vector3.new(0.12, 0.18, shape.length - 4.6),
				CFrame.new(sx * (shape.width / 2 - 0.2), bodyY + 0.25, 0),
				accent
			)
		)
	end
	box(
		Vector3.new(1, 0.12, shape.length - 2.2),
		CFrame.new(0, bodyY + shape.body / 2 + 0.02, 0),
		accent
	)
	if shape.scoop then
		box(
			Vector3.new(2, 0.5, 2.4),
			CFrame.new(0, bodyY + shape.body / 2 + 0.25, -shape.length / 4),
			paint
		)
	end
	return bodyY + shape.body / 2
end

local function cabin(model: Model, root: Part, shape: Shape, top: number, paint: Color3)
	local width = shape.width - 1.3
	local y = top + shape.cabinHeight / 2
	local z = shape.cabinOffset
	local roof = shape.cabinLength * 0.5
	local slope = (shape.cabinLength - roof) / 2
	local function glass(part: BasePart)
		welded(root, part)
	end
	glass(Parts.block(model, {
		size = Vector3.new(width, shape.cabinHeight, roof),
		cframe = CFrame.new(0, y, z),
		color = GLASS,
		reflectance = 0.35,
	}))
	glass(Parts.wedge(model, {
		size = Vector3.new(width, shape.cabinHeight, slope * 1.3),
		cframe = CFrame.new(0, y, z - roof / 2 - slope * 0.65),
		color = GLASS,
		reflectance = 0.35,
	}))
	glass(Parts.wedge(model, {
		size = Vector3.new(width, shape.cabinHeight, slope),
		cframe = CFrame.new(0, y, z + roof / 2 + slope / 2) * CFrame.Angles(0, math.pi, 0),
		color = GLASS,
		reflectance = 0.35,
	}))
	welded(
		root,
		Parts.block(model, {
			size = Vector3.new(width + 0.15, 0.22, roof + 0.2),
			cframe = CFrame.new(0, top + shape.cabinHeight + 0.08, z),
			color = paint,
			reflectance = 0.2,
		})
	)
end

local function lights(model: Model, root: Part, shape: Shape, top: number)
	local y = top - shape.body / 2 + 0.2
	for _, sx in { -1, 1 } do
		local x = sx * (shape.width / 2 - 1.2)
		welded(
			root,
			Parts.neon(
				model,
				Vector3.new(1.3, 0.35, 0.2),
				CFrame.new(x, y, -(shape.length / 2 - 0.35)),
				Color3.fromRGB(255, 244, 200)
			)
		)
		welded(
			root,
			Parts.neon(
				model,
				Vector3.new(1.5, 0.4, 0.2),
				CFrame.new(x, y + 0.1, shape.length / 2 + 0.05),
				Color3.fromRGB(255, 40, 80)
			)
		)
	end
end

local function spoiler(
	model: Model,
	root: Part,
	shape: Shape,
	top: number,
	paint: Color3,
	accent: Color3
)
	if shape.spoiler <= 0 then
		return
	end
	local z = shape.length / 2 - 0.9
	for _, sx in { -1, 1 } do
		welded(
			root,
			Parts.block(model, {
				size = Vector3.new(0.3, shape.spoiler, 0.5),
				cframe = CFrame.new(sx * (shape.width / 2 - 1.1), top + shape.spoiler / 2, z),
				color = TIRE,
			})
		)
	end
	welded(
		root,
		Parts.block(model, {
			size = Vector3.new(shape.width - 0.6, 0.25, 1.1),
			cframe = CFrame.new(0, top + shape.spoiler, z),
			color = paint,
			reflectance = 0.2,
		})
	)
	welded(
		root,
		Parts.neon(
			model,
			Vector3.new(shape.width - 0.7, 0.12, 0.15),
			CFrame.new(0, top + shape.spoiler, z + 0.58),
			accent
		)
	)
end

local function underglow(model: Model, root: Part, shape: Shape, color: Color3)
	local glow = Parts.block(model, {
		size = Vector3.new(shape.width - 0.4, 0.12, shape.length - 2),
		cframe = CFrame.new(0, 0.35, 0),
		color = color,
		material = Enum.Material.Neon,
		transparency = 0.25,
		name = "Underglow",
	})
	welded(root, glow)
	Parts.light(glow, color, 16, 2.5)
end

local function trail(model: Model, root: Part, shape: Shape, cosmetic: Cosmetics.Cosmetic)
	for _, sx in { -1, 1 } do
		local x = sx * (shape.width / 2 - 1)
		local upper = Instance.new("Attachment")
		upper.Position = Vector3.new(x, 2, shape.length / 2)
		upper.Parent = root
		local lower = Instance.new("Attachment")
		lower.Position = Vector3.new(x, 1.2, shape.length / 2)
		lower.Parent = root
		local effect = Instance.new("Trail")
		effect.Name = "CosmeticTrail"
		effect.Attachment0 = upper
		effect.Attachment1 = lower
		effect.Color = ColorSequence.new(
			Parts.rgb(cosmetic.color),
			Parts.rgb(cosmetic.accent or cosmetic.color)
		)
		effect.Transparency = NumberSequence.new(0.15, 1)
		effect.Lifetime = 0.7
		effect.LightEmission = 1
		effect.FaceCamera = true
		effect.Parent = model
	end
end

-- Guardabarros, espejos y la cola: es lo que más se ve manejando.
local function details(
	model: Model,
	root: Part,
	shape: Shape,
	top: number,
	paint: Color3,
	accent: Color3
)
	local function add(size: Vector3, at: CFrame, color: Color3, material: Enum.Material?)
		welded(
			root,
			Parts.block(model, {
				size = size,
				cframe = at,
				color = color,
				material = material,
				reflectance = if material then 0 else 0.15,
			})
		)
	end
	local rear = shape.length / 2
	local wheelZ = rear - shape.wheel * 0.9
	local middle = top - shape.body / 2
	for _, sx in { -1, 1 } do
		local x = sx * (shape.width / 2 - 0.25)
		for _, sz in { -1, 1 } do
			add(
				Vector3.new(1.5, 0.45, shape.wheel + 0.7),
				CFrame.new(x, shape.wheel + 0.15, sz * wheelZ),
				paint
			)
		end
		-- Espejos.
		add(
			Vector3.new(1, 0.55, 0.45),
			CFrame.new(
				sx * (shape.width / 2 + 0.2),
				top + 0.45,
				shape.cabinOffset - shape.cabinLength / 2
			),
			paint
		)
		add(
			Vector3.new(0.7, 0.55, 0.7),
			CFrame.new(sx * 1.3, middle - shape.body / 2, rear + 0.2),
			TIRE
		)
		add(
			Vector3.new(0.4, 0.3, 0.15),
			CFrame.new(sx * 1.3, middle - shape.body / 2, rear + 0.58),
			Color3.fromRGB(255, 170, 60),
			Enum.Material.Neon
		)
	end
	-- Paragolpes, difusor, patente y barra de luz de lado a lado.
	add(
		Vector3.new(shape.width - 0.2, 0.55, 0.7),
		CFrame.new(0, middle - shape.body / 2 + 0.1, rear),
		TIRE
	)
	add(
		Vector3.new(shape.width - 0.2, 0.35, 1),
		CFrame.new(0, shape.wheel * 0.42, -rear + 0.1),
		TIRE
	)
	add(
		Vector3.new(shape.width - 1, 0.22, 0.14),
		CFrame.new(0, middle + 0.45, rear + 0.08),
		Color3.fromRGB(255, 30, 80),
		Enum.Material.Neon
	)
	add(
		Vector3.new(1.8, 0.6, 0.12),
		CFrame.new(0, middle - 0.15, rear + 0.1),
		Color3.fromRGB(245, 245, 255)
	)
	add(
		Vector3.new(shape.width - 0.4, 0.14, 0.14),
		CFrame.new(0, shape.wheel * 0.45, rear + 0.3),
		accent,
		Enum.Material.Neon
	)
end

function CarBuilder.build(carId: string, look: Look): Model
	local car = Cars.get(carId) or assert(Cars.get(Cars.starterId), "no starter car")
	local shape = SHAPES[car.body]
	local paint, accent = paintOf(car, look)
	local model, root = newModel(car.name)
	wheels(model, root, shape, accent)
	local top = chassis(model, root, shape, paint, accent)
	cabin(model, root, shape, top, paint)
	lights(model, root, shape, top)
	details(model, root, shape, top, paint, accent)
	spoiler(model, root, shape, top, paint, accent)
	local glow = look.underglow and Cosmetics.get(look.underglow)
	if glow then
		underglow(model, root, shape, Parts.rgb(glow.color))
	end
	local streak = look.trail and Cosmetics.get(look.trail)
	if streak then
		trail(model, root, shape, streak)
	end
	return model
end

return CarBuilder
