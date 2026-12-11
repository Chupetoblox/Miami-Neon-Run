--!strict
-- Dibuja en el cliente la ciudad de una zona a partir de su layout.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.art.Parts)
local Props = require(Shared.art.Props)
local Zones = require(Shared.config.Zones)
local CityLayout = require(Shared.logic.CityLayout)
local Rng = require(Shared.logic.Rng)

local CityBuilder = {}

-- La ciudad vive lejos del garage.
CityBuilder.origin = Vector3.new(0, 0, 5000)

type Context = {
	folder: Folder,
	layout: CityLayout.Layout,
	zone: Zones.Zone,
	accent: Color3,
	secondary: Color3,
	signs: number,
	lights: number,
}

local MAX_SIGNS = 26
local MAX_LIGHTS = 36
local ASPHALT = Color3.fromRGB(26, 20, 44)

local function at(x: number, y: number, z: number): Vector3
	return CityBuilder.origin + Vector3.new(x, y, z)
end

local function box(context: Context, size: Vector3, position: Vector3, color: Color3): Part
	return Parts.block(
		context.folder,
		{ size = size, cframe = CFrame.new(position), color = color }
	)
end

local function glow(
	context: Context,
	size: Vector3,
	position: Vector3,
	color: Color3,
	transparency: number?
): Part
	return Parts.block(context.folder, {
		size = size,
		cframe = CFrame.new(position),
		color = color,
		material = Enum.Material.Neon,
		transparency = transparency,
	})
end

local function ground(context: Context)
	local layout = context.layout
	local size = layout.half * 2 + layout.roadWidth
	-- Asfalto mojado: oscuro y reflectante.
	Parts.block(context.folder, {
		size = Vector3.new(size, 2, size),
		cframe = CFrame.new(at(0, -1, 0)),
		color = ASPHALT,
		reflectance = 0.14,
		name = "Road",
	})
	box(context, Vector3.new(4000, 1, 4000), at(0, -14, 0), Color3.fromRGB(24, 14, 58)).Reflectance =
		0.4
	for _, side in { -1, 1 } do
		glow(context, Vector3.new(size, 1.2, 1), at(0, 1, side * size / 2), context.accent)
		glow(context, Vector3.new(1, 1.2, size), at(side * size / 2, 1, 0), context.accent)
	end
end

local function markings(context: Context)
	local layout = context.layout
	local length = layout.half * 2
	local line = context.secondary
	for column = 0, layout.cellsX do
		local x = -layout.half + column * layout.spacingX
		for z = -layout.half + 12, layout.half - 12, 34 do
			glow(context, Vector3.new(0.7, 0.1, 10), at(x, 0.06, z), line, 0.35)
		end
	end
	for row = 0, layout.cellsZ do
		local z = -layout.half + row * layout.spacingZ
		glow(context, Vector3.new(length, 0.1, 0.5), at(0, 0.05, z), context.accent, 0.55)
	end
end

local function sidewalk(context: Context, block: CityLayout.Block, color: Color3)
	box(
		context,
		Vector3.new(block.halfX * 2, 0.5, block.halfZ * 2),
		at(block.x, 0.25, block.z),
		color
	)
	-- Cordón de neón: marca dónde empieza la pared.
	local trim = if block.variant % 2 == 0 then context.accent else context.secondary
	for _, side in { -1, 1 } do
		glow(
			context,
			Vector3.new(block.halfX * 2, 0.35, 0.6),
			at(block.x, 0.65, block.z + side * block.halfZ),
			trim,
			0.15
		)
		glow(
			context,
			Vector3.new(0.6, 0.35, block.halfZ * 2),
			at(block.x + side * block.halfX, 0.65, block.z),
			trim,
			0.15
		)
	end
end

local function sign(
	context: Context,
	rng: Rng.Rng,
	position: Vector3,
	facing: number,
	width: number
)
	if context.signs >= MAX_SIGNS then
		return
	end
	context.signs += 1
	local text = Props.signNames[rng.int(1, #Props.signNames)]
	local color = if rng.number() < 0.5 then context.accent else context.secondary
	Parts.sign(
		context.folder,
		Vector3.new(width, width * 0.26, 1),
		CFrame.new(position) * CFrame.Angles(0, facing, 0),
		text,
		color
	)
end

local function tower(
	context: Context,
	rng: Rng.Rng,
	x: number,
	z: number,
	width: number,
	depth: number,
	height: number
)
	local shade = rng.int(0, 2)
	local colors = {
		Color3.fromRGB(52, 30, 86),
		Color3.fromRGB(34, 34, 78),
		Color3.fromRGB(78, 32, 82),
	}
	box(context, Vector3.new(width, height, depth), at(x, height / 2, z), colors[shade + 1])
	local trim = if rng.number() < 0.5 then context.accent else context.secondary
	glow(context, Vector3.new(width + 0.8, 0.8, depth + 0.8), at(x, height, z), trim)
	local floors = math.min(4, math.floor(height / 12))
	for floor = 1, floors do
		glow(
			context,
			Vector3.new(width + 0.3, 1.1, depth + 0.3),
			at(x, floor * height / (floors + 1), z),
			if floor % 2 == 0 then trim else Color3.fromRGB(255, 214, 150),
			0.5
		)
	end
end

local function buildings(
	context: Context,
	block: CityLayout.Block,
	rng: Rng.Rng,
	minimum: number,
	maximum: number
)
	local width, depth = block.halfX * 2 - 8, block.halfZ * 2 - 8
	if rng.number() < 0.45 then
		tower(context, rng, block.x, block.z, width, depth, rng.range(minimum, maximum))
	else
		for _, side in { -1, 1 } do
			tower(
				context,
				rng,
				block.x + side * width / 4,
				block.z,
				width / 2 - 3,
				depth,
				rng.range(minimum, maximum)
			)
		end
	end
	if rng.number() < 0.55 then
		sign(context, rng, at(block.x, 11, block.z + block.halfZ - 2.5), 0, math.min(34, width))
	end
end

local function palms(context: Context, block: CityLayout.Block, rng: Rng.Rng, count: number)
	for _ = 1, count do
		local x = block.x + rng.range(-block.halfX + 5, block.halfX - 5)
		local z = block.z + rng.range(-block.halfZ + 5, block.halfZ - 5)
		Props.palm(
			context.folder,
			at(x, 0, z),
			rng.range(15, 24),
			rng.range(0, 6.28),
			if rng.number() < 0.4 then context.accent else nil
		)
	end
end

local function beachBlock(context: Context, block: CityLayout.Block, rng: Rng.Rng)
	if block.open then
		-- Arena que se puede cruzar, con sombrillas.
		box(
			context,
			Vector3.new(block.halfX * 2, 0.2, block.halfZ * 2),
			at(block.x, 0.1, block.z),
			Color3.fromRGB(255, 188, 150)
		)
		palms(context, block, rng, 3)
		for _ = 1, 3 do
			local x = block.x + rng.range(-30, 30)
			local z = block.z + rng.range(-30, 30)
			box(context, Vector3.new(0.4, 5, 0.4), at(x, 2.5, z), Color3.new(1, 1, 1))
			Parts.block(context.folder, {
				size = Vector3.new(0.8, 8, 8),
				cframe = CFrame.new(at(x, 5.2, z)) * CFrame.Angles(0, 0, math.pi / 2),
				color = if rng.number() < 0.5 then context.accent else context.secondary,
				shape = Enum.PartType.Cylinder,
			})
		end
	else
		sidewalk(context, block, context.zone.ground and Parts.rgb(context.zone.ground))
		buildings(context, block, rng, 14, 34)
		palms(context, block, rng, 1)
	end
end

local function downtownBlock(context: Context, block: CityLayout.Block, rng: Rng.Rng)
	if block.open then
		box(
			context,
			Vector3.new(block.halfX * 2, 0.2, block.halfZ * 2),
			at(block.x, 0.1, block.z),
			Color3.fromRGB(70, 44, 110)
		)
		palms(context, block, rng, 4)
		glow(context, Vector3.new(12, 0.4, 12), at(block.x, 0.4, block.z), context.accent, 0.4)
	else
		sidewalk(context, block, Parts.rgb(context.zone.ground))
		buildings(context, block, rng, 34, 96)
	end
end

local function mangrove(context: Context, rng: Rng.Rng, x: number, z: number)
	local height = rng.range(7, 15)
	box(context, Vector3.new(2, height, 2), at(x, height / 2, z), Color3.fromRGB(70, 52, 46))
	Parts.block(context.folder, {
		size = Vector3.one * rng.range(10, 16),
		cframe = CFrame.new(at(x, height + 2, z)),
		color = Color3.fromRGB(30, rng.int(100, 150), 80),
		shape = Enum.PartType.Ball,
	})
end

local function swampBlock(context: Context, block: CityLayout.Block, rng: Rng.Rng)
	if block.open then
		local water = box(
			context,
			Vector3.new(block.halfX * 2, 0.2, block.halfZ * 2),
			at(block.x, 0.1, block.z),
			Color3.fromRGB(26, 96, 92)
		)
		water.Reflectance = 0.25
		for _ = 1, 4 do
			glow(
				context,
				Vector3.new(0.5, 0.5, 0.5),
				at(block.x + rng.range(-40, 40), rng.range(2, 6), block.z + rng.range(-40, 40)),
				context.secondary
			)
		end
	else
		sidewalk(context, block, Parts.rgb(context.zone.ground))
		for _ = 1, 7 do
			mangrove(
				context,
				rng,
				block.x + rng.range(-block.halfX + 7, block.halfX - 7),
				block.z + rng.range(-block.halfZ + 7, block.halfZ - 7)
			)
		end
		if rng.number() < 0.2 then
			sign(context, rng, at(block.x, 12, block.z + block.halfZ), 0, 26)
		end
	end
end

local function skywayBlock(context: Context, block: CityLayout.Block, rng: Rng.Rng)
	-- Autopista elevada: entre carriles se ve la ciudad allá abajo.
	local width, depth = block.halfX * 2, block.halfZ * 2
	for _, side in { -1, 1 } do
		box(
			context,
			Vector3.new(1.5, 4, depth),
			at(block.x + side * block.halfX, 2, block.z),
			Color3.fromRGB(60, 62, 110)
		)
		glow(
			context,
			Vector3.new(0.8, 0.5, depth),
			at(block.x + side * block.halfX, 4.2, block.z),
			context.accent
		)
		box(
			context,
			Vector3.new(width, 4, 1.5),
			at(block.x, 2, block.z + side * block.halfZ),
			Color3.fromRGB(60, 62, 110)
		)
		glow(
			context,
			Vector3.new(width, 0.5, 0.8),
			at(block.x, 4.2, block.z + side * block.halfZ),
			context.secondary
		)
	end
	box(
		context,
		Vector3.new(width - 2, 0.3, depth - 2),
		at(block.x, 0.15, block.z),
		Color3.fromRGB(10, 10, 28)
	)
	for _ = 1, 3 do
		local height = rng.range(10, 46)
		tower(
			context,
			rng,
			block.x + rng.range(-30, 30),
			block.z + rng.range(-depth / 3, depth / 3),
			14,
			14,
			height
		)
	end
	if rng.number() < 0.3 then
		sign(context, rng, at(block.x, 18, block.z + block.halfZ), 0, 36)
	end
end

local function containers(context: Context, rng: Rng.Rng, block: CityLayout.Block)
	local colors = {
		Color3.fromRGB(255, 110, 70),
		Color3.fromRGB(60, 170, 220),
		Color3.fromRGB(190, 70, 190),
		Color3.fromRGB(240, 190, 60),
	}
	for x = -block.halfX + 8, block.halfX - 8, 15 do
		for level = 1, rng.int(1, 3) do
			box(
				context,
				Vector3.new(12, 7, block.halfZ * 2 - 8),
				at(block.x + x, level * 7 - 3.2, block.z),
				colors[rng.int(1, #colors)]
			)
		end
	end
end

local function portBlock(context: Context, block: CityLayout.Block, rng: Rng.Rng)
	if block.open then
		box(
			context,
			Vector3.new(block.halfX * 2, 0.2, block.halfZ * 2),
			at(block.x, 0.1, block.z),
			Parts.rgb(context.zone.ground)
		)
		-- Grúa decorativa.
		if rng.number() < 0.25 then
			box(
				context,
				Vector3.new(3, 60, 3),
				at(block.x, 30, block.z),
				Color3.fromRGB(240, 170, 50)
			)
			box(
				context,
				Vector3.new(50, 2.5, 3),
				at(block.x + 16, 60, block.z),
				Color3.fromRGB(240, 170, 50)
			)
			glow(
				context,
				Vector3.new(1.5, 1.5, 1.5),
				at(block.x + 40, 58, block.z),
				Color3.fromRGB(255, 50, 80)
			)
		end
	else
		sidewalk(context, block, Parts.rgb(context.zone.ground))
		containers(context, rng, block)
	end
end

local BLOCKS = {
	beach = beachBlock,
	downtown = downtownBlock,
	swamp = swampBlock,
	skyway = skywayBlock,
	port = portBlock,
}

local function ramp(context: Context, info: CityLayout.Ramp)
	local base = CFrame.new(at(info.x, 0, info.z)) * CFrame.Angles(0, info.heading, 0)
	for _, side in { -1, 1 } do
		-- Dos cuñas enfrentadas: se puede saltar en los dos sentidos.
		local turn = if side == 1 then math.pi else 0
		Parts.wedge(context.folder, {
			size = Vector3.new(13, 3.2, 8),
			cframe = base * CFrame.new(0, 1.6, side * 4) * CFrame.Angles(0, turn, 0),
			color = Color3.fromRGB(84, 62, 130),
			reflectance = 0.1,
		})
	end
	Parts.neon(
		context.folder,
		Vector3.new(13.4, 0.3, 0.8),
		base * CFrame.new(0, 3.35, 0),
		context.secondary
	)
	for _, side in { -6.6, 6.6 } do
		Parts.neon(
			context.folder,
			Vector3.new(0.4, 0.4, 17),
			base * CFrame.new(side, 0.3, 0),
			context.accent
		)
	end
end

local function gator(context: Context, base: CFrame)
	local skin = Color3.fromRGB(66, 160, 70)
	local function piece(size: Vector3, offset: Vector3, color: Color3?)
		Parts.block(
			context.folder,
			{ size = size, cframe = base * CFrame.new(offset), color = color or skin }
		)
	end
	piece(Vector3.new(3.4, 1.4, 7), Vector3.new(0, 0.9, 0))
	piece(Vector3.new(2.4, 1, 3.6), Vector3.new(0, 0.8, -5))
	piece(Vector3.new(1.8, 0.8, 4), Vector3.new(0, 0.7, 5))
	for _, x in { -0.8, 0.8 } do
		Parts.neon(
			context.folder,
			Vector3.new(0.5, 0.5, 0.5),
			base * CFrame.new(x, 1.7, -4),
			Color3.fromRGB(255, 230, 60)
		)
		for _, z in { -2.4, 2.4 } do
			piece(Vector3.new(1.4, 0.6, 1.2), Vector3.new(x * 2.8, 0.3, z))
		end
	end
end

local function hazard(context: Context, info: CityLayout.Hazard, rng: Rng.Rng)
	local base = CFrame.new(at(info.x, 0, info.z)) * CFrame.Angles(0, rng.range(0, 6.28), 0)
	local kind = context.zone.hazardKind
	if kind == "gator" then
		gator(context, base)
	elseif kind == "crate" then
		Parts.block(context.folder, {
			size = Vector3.new(6, 6, 6),
			cframe = base * CFrame.new(0, 3, 0),
			color = Color3.fromRGB(180, 120, 70),
		})
		Parts.neon(
			context.folder,
			Vector3.new(6.2, 0.8, 6.2),
			base * CFrame.new(0, 3, 0),
			context.accent
		)
	else
		Parts.block(context.folder, {
			size = Vector3.new(9, 3, 2),
			cframe = base * CFrame.new(0, 1.5, 0),
			color = Color3.fromRGB(240, 240, 250),
		})
		for x = -3, 3, 3 do
			Parts.neon(
				context.folder,
				Vector3.new(1.4, 2.4, 2.2),
				base * CFrame.new(x, 1.5, 0),
				Color3.fromRGB(255, 120, 40)
			)
		end
	end
end

local function lamps(context: Context)
	local layout = context.layout
	for column = 1, layout.cellsX - 1, 2 do
		for row = 1, layout.cellsZ - 1, 2 do
			local x = -layout.half + column * layout.spacingX + layout.roadWidth / 2 - 2
			local z = -layout.half + row * layout.spacingZ + layout.roadWidth / 2 - 2
			context.lights += 1
			Props.lamp(context.folder, at(x, 0, z), context.secondary, context.lights <= MAX_LIGHTS)
		end
	end
end

-- Construye la zona. Cede el control cada tanto para no congelar el cliente.
function CityBuilder.build(layout: CityLayout.Layout): Folder
	local zone = assert(Zones.get(layout.zoneId), "unknown zone")
	local folder = Instance.new("Folder")
	folder.Name = `City_{zone.id}`
	local context: Context = {
		folder = folder,
		layout = layout,
		zone = zone,
		accent = Parts.rgb(zone.accent),
		secondary = Parts.rgb(zone.secondary),
		signs = 0,
		lights = 0,
	}
	ground(context)
	markings(context)
	local started = os.clock()
	for _, block in layout.blocks do
		BLOCKS[zone.theme](context, block, Rng.new(block.variant))
		if os.clock() - started > 0.012 then
			task.wait()
			started = os.clock()
		end
	end
	for _, info in layout.ramps do
		ramp(context, info)
	end
	local rng = Rng.new(zone.seed + 99)
	for _, info in layout.hazards do
		hazard(context, info, rng)
	end
	if zone.theme ~= "skyway" then
		lamps(context)
	end
	return folder
end

return CityBuilder
