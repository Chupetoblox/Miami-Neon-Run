--!strict
--[[
	Arma un tramo de avenida con su paisaje. El tramo se construye en el origen,
	avanzando hacia -Z, y después se mueve entero a su lugar.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.art.Parts)
local Props = require(Shared.art.Props)
local TrackConfig = require(Shared.config.Track)
local Zones = require(Shared.config.Zones)
local Rng = require(Shared.logic.Rng)
local Buildings = require(script.Parent.Buildings)

local RoadBuilder = {}

local rgb = Color3.fromRGB

local LENGTH = TrackConfig.chunkLength
local EDGE = TrackConfig.halfWidth + 2
local SIDEWALK = 15
-- Donde empiezan los frentes de los edificios.
local FRONT = EDGE + SIDEWALK

local ASPHALT = rgb(74, 60, 104)
local PAINT = rgb(235, 232, 255)

type Context = {
	model: Model,
	zone: Zones.Zone,
	accent: Color3,
	secondary: Color3,
	ground: Color3,
	rng: Rng.Rng,
	variant: number,
}

local function box(context: Context, size: Vector3, position: Vector3, color: Color3): Part
	return Parts.block(context.model, { size = size, cframe = CFrame.new(position), color = color })
end

local function glow(
	context: Context,
	size: Vector3,
	position: Vector3,
	color: Color3,
	transparency: number?
): Part
	return Parts.block(context.model, {
		size = size,
		cframe = CFrame.new(position),
		color = color,
		material = Enum.Material.Neon,
		transparency = transparency,
	})
end

-- Asfalto mojado, carriles y bordes brillantes.
local function road(context: Context)
	Parts.block(context.model, {
		size = Vector3.new(EDGE * 2, 2, LENGTH),
		cframe = CFrame.new(0, -1, -LENGTH / 2),
		color = ASPHALT,
		reflectance = 0.1,
		name = "Road",
	})
	for lane = 1, TrackConfig.laneCount - 1 do
		local x = -TrackConfig.halfWidth + lane * TrackConfig.laneWidth
		for z = 10, LENGTH - 10, 30 do
			glow(context, Vector3.new(0.45, 0.08, 12), Vector3.new(x, 0.05, -z), PAINT, 0.25)
		end
	end
	for _, side in { -1, 1 } do
		glow(
			context,
			Vector3.new(0.7, 0.1, LENGTH),
			Vector3.new(side * (TrackConfig.halfWidth + 0.6), 0.06, -LENGTH / 2),
			context.accent
		)
		glow(
			context,
			Vector3.new(0.5, 0.7, LENGTH),
			Vector3.new(side * EDGE, 0.35, -LENGTH / 2),
			context.secondary,
			0.1
		)
	end
end

local function sidewalk(context: Context, side: number)
	local x = side * (EDGE + SIDEWALK / 2)
	box(
		context,
		Vector3.new(SIDEWALK, 1.4, LENGTH),
		Vector3.new(x, -0.4, -LENGTH / 2),
		context.ground
	)
	for z = 20, LENGTH - 20, 40 do
		box(
			context,
			Vector3.new(SIDEWALK, 0.08, 0.6),
			Vector3.new(x, 0.34, -z),
			context.ground:Lerp(Color3.new(0, 0, 0), 0.3)
		)
	end
end

local function palmRow(context: Context, side: number, offset: number)
	for z = offset, LENGTH - 1, 48 do
		Props.palm(
			context.model,
			Vector3.new(side * (EDGE + 5), 0.3, -z),
			context.rng.range(19, 25),
			context.rng.range(0, 6.28),
			context.accent
		)
	end
end

local function lampRow(context: Context, side: number, offset: number)
	for z = offset, LENGTH - 1, 80 do
		local x = side * (EDGE + 1.5)
		box(context, Vector3.new(0.5, 17, 0.5), Vector3.new(x, 8.5, -z), rgb(48, 38, 76))
		box(
			context,
			Vector3.new(5, 0.35, 0.35),
			Vector3.new(x - side * 2.4, 17, -z),
			rgb(48, 38, 76)
		)
		local bulb = glow(
			context,
			Vector3.new(2.6, 0.45, 1.1),
			Vector3.new(x - side * 4.6, 16.8, -z),
			context.secondary
		)
		if z == offset then
			Parts.light(bulb, context.secondary, 34, 1.4)
		end
	end
end

local function city(
	context: Context,
	side: number,
	minimum: number,
	maximum: number,
	night: boolean
)
	local z = 0
	while z < LENGTH - 12 do
		local width = math.min(context.rng.range(26, 46), LENGTH - z)
		local base = CFrame.new(side * FRONT, 0, -(z + width / 2))
		-- +X local tiene que mirar a la calle.
		if side > 0 then
			base *= CFrame.Angles(0, math.pi, 0)
		end
		Buildings.deco(
			context.model,
			base,
			width - 3,
			context.rng.range(minimum, maximum),
			night,
			{ accent = context.accent, secondary = context.secondary },
			context.rng
		)
		z += width
	end
end

local function water(context: Context, side: number, color: Color3)
	local sea = box(
		context,
		Vector3.new(420, 1, LENGTH),
		Vector3.new(side * (FRONT + 210), -3, -LENGTH / 2),
		color
	)
	sea.Reflectance = 0.3
	-- Destellos del atardecer sobre el agua.
	for _ = 1, 14 do
		glow(
			context,
			Vector3.new(context.rng.range(5, 16), 0.1, 0.5),
			Vector3.new(
				side * (FRONT + context.rng.range(10, 150)),
				-2.4,
				-context.rng.range(0, LENGTH)
			),
			context.secondary,
			0.35
		)
	end
end

local function umbrella(context: Context, x: number, z: number)
	box(context, Vector3.new(0.4, 6, 0.4), Vector3.new(x, 3, z), PAINT)
	Parts.block(context.model, {
		size = Vector3.new(0.9, 8, 8),
		cframe = CFrame.new(x, 6.2, z) * CFrame.Angles(0, 0, math.pi / 2),
		color = if context.rng.number() < 0.5 then context.accent else context.secondary,
		shape = Enum.PartType.Cylinder,
	})
end

-- Rambla: ciudad a la derecha y mar con playa a la izquierda.
local function beach(context: Context)
	sidewalk(context, -1)
	sidewalk(context, 1)
	city(context, 1, 22, 48, false)
	box(
		context,
		Vector3.new(30, 1, LENGTH),
		Vector3.new(-(FRONT + 12), -1.6, -LENGTH / 2),
		rgb(255, 196, 150)
	)
	water(context, -1, rgb(54, 40, 140))
	for z = 18, LENGTH - 18, 44 do
		umbrella(context, -(FRONT + context.rng.range(2, 14)), -z)
		Props.palm(
			context.model,
			Vector3.new(-(FRONT + context.rng.range(4, 20)), -1, -(z + 20)),
			context.rng.range(14, 22),
			context.rng.range(0, 6.28),
			nil
		)
	end
	palmRow(context, -1, 12)
	palmRow(context, 1, 36)
	lampRow(context, -1, 40)
end

local function downtown(context: Context)
	for _, side in { -1, 1 } do
		sidewalk(context, side)
		city(context, side, 40, 105, true)
		lampRow(context, side, if side < 0 then 20 else 60)
	end
	palmRow(context, 1, 24)
end

local function mangrove(context: Context, x: number, z: number)
	local height = context.rng.range(8, 18)
	box(context, Vector3.new(2, height + 4, 2), Vector3.new(x, height / 2 - 2, z), rgb(78, 56, 50))
	for _ = 1, 3 do
		Parts.block(context.model, {
			size = Vector3.one * context.rng.range(9, 15),
			cframe = CFrame.new(
				x + context.rng.range(-4, 4),
				height + context.rng.range(0, 5),
				z + context.rng.range(-4, 4)
			),
			color = rgb(26, context.rng.int(95, 150), 82),
			shape = Enum.PartType.Ball,
		})
	end
end

local function swamp(context: Context)
	for _, side in { -1, 1 } do
		water(context, side, rgb(20, 78, 76))
		sidewalk(context, side)
		for z = 8, LENGTH - 8, 20 do
			mangrove(context, side * (FRONT + context.rng.range(0, 34)), -z)
		end
		for z = 6, LENGTH - 6, 16 do
			box(
				context,
				Vector3.new(1, 4, 1),
				Vector3.new(side * (EDGE + 2), 2, -z),
				rgb(120, 86, 60)
			)
			glow(
				context,
				Vector3.new(0.5, 0.5, 0.5),
				Vector3.new(side * (EDGE + 2), 4.3, -z),
				context.secondary
			)
		end
	end
end

-- Autopista elevada: barandas, columnas y la ciudad allá abajo.
local function skyway(context: Context)
	for _, side in { -1, 1 } do
		local x = side * (EDGE + 1)
		box(context, Vector3.new(2, 4, LENGTH), Vector3.new(x, 1, -LENGTH / 2), rgb(66, 70, 120))
		glow(context, Vector3.new(1, 0.6, LENGTH), Vector3.new(x, 3.3, -LENGTH / 2), context.accent)
		for z = 20, LENGTH - 20, 50 do
			local height = context.rng.range(20, 90)
			local base = CFrame.new(side * (FRONT + context.rng.range(18, 60)), -70, -z)
			if side > 0 then
				base *= CFrame.Angles(0, math.pi, 0)
			end
			Buildings.deco(
				context.model,
				base,
				context.rng.range(18, 32),
				height + 30,
				true,
				{ accent = context.accent, secondary = context.secondary },
				context.rng
			)
		end
		lampRow(context, side, if side < 0 then 30 else 70)
	end
	box(context, Vector3.new(10, 70, 8), Vector3.new(0, -37, -LENGTH / 2), rgb(60, 62, 108))
	box(context, Vector3.new(900, 1, LENGTH), Vector3.new(0, -74, -LENGTH / 2), rgb(16, 14, 40))
end

local function crane(context: Context, x: number, z: number)
	local orange = rgb(244, 160, 48)
	box(context, Vector3.new(3, 70, 3), Vector3.new(x, 35, z), orange)
	box(context, Vector3.new(44, 2.5, 3), Vector3.new(x - math.sign(x) * 16, 70, z), orange)
	glow(context, Vector3.new(1.6, 1.6, 1.6), Vector3.new(x, 73, z), rgb(255, 50, 80))
end

local function port(context: Context)
	local colors = { rgb(236, 100, 66), rgb(56, 160, 214), rgb(180, 66, 184), rgb(232, 182, 56) }
	for _, side in { -1, 1 } do
		sidewalk(context, side)
		water(context, side, rgb(34, 34, 92))
		box(
			context,
			Vector3.new(40, 1.2, LENGTH),
			Vector3.new(side * (FRONT + 18), -0.6, -LENGTH / 2),
			context.ground
		)
		for z = 14, LENGTH - 14, 27 do
			for level = 1, context.rng.int(1, 4) do
				local color = colors[context.rng.int(1, #colors)]
				local x = side * (FRONT + context.rng.range(5, 9))
				box(context, Vector3.new(11, 8, 24), Vector3.new(x, level * 8.2 - 4, -z), color)
				glow(
					context,
					Vector3.new(0.2, 0.3, 22),
					Vector3.new(x - side * 5.6, level * 8.2 - 0.6, -z),
					context.secondary,
					0.4
				)
			end
		end
		lampRow(context, side, if side < 0 then 25 else 65)
	end
	crane(context, FRONT + 34, -LENGTH * 0.3)
	crane(context, -(FRONT + 34), -LENGTH * 0.75)
end

-- Arco de neón que cruza la avenida.
local function arch(context: Context)
	local z = -LENGTH * 0.5
	for _, side in { -1, 1 } do
		box(
			context,
			Vector3.new(1.6, 30, 1.6),
			Vector3.new(side * (EDGE + 3), 15, z),
			rgb(40, 28, 66)
		)
		glow(
			context,
			Vector3.new(0.4, 28, 0.4),
			Vector3.new(side * (EDGE + 1.9), 15, z + 0.4),
			context.accent
		)
	end
	box(context, Vector3.new(EDGE * 2 + 7.6, 1.2, 1.6), Vector3.new(0, 30, z), rgb(40, 28, 66))
	glow(
		context,
		Vector3.new(EDGE * 2 + 5, 0.4, 0.4),
		Vector3.new(0, 29, z + 0.9),
		context.secondary
	)
	Parts.sign(
		context.model,
		Vector3.new(30, 6, 1),
		CFrame.new(0, 34, z),
		if context.variant % 4 == 0 then string.upper(context.zone.name) else "PALM SHORES",
		context.accent
	)
end

local THEMES: { [string]: (Context) -> () } = {
	beach = beach,
	downtown = downtown,
	swamp = swamp,
	skyway = skyway,
	port = port,
}

function RoadBuilder.build(zoneId: string, variant: number): Model
	local zone = assert(Zones.get(zoneId), "unknown zone")
	local model = Instance.new("Model")
	model.Name = `{zoneId}_{variant}`
	local context: Context = {
		model = model,
		zone = zone,
		accent = Parts.rgb(zone.accent),
		secondary = Parts.rgb(zone.secondary),
		ground = Parts.rgb(zone.ground),
		rng = Rng.new(variant * 131 + 7),
		variant = variant,
	}
	road(context)
	THEMES[zone.theme](context)
	if variant % 4 == 0 then
		arch(context)
	end
	model.WorldPivot = CFrame.new()
	return model
end

return RoadBuilder
