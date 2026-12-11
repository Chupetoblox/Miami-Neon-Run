--!strict
--[[
	Geometría jugable de una zona: calles en grilla, manzanas, rampas y obstáculos.
	Es determinista (sale de la semilla), así server y cliente ven la misma ciudad.
	Coordenadas planas (x, z) centradas en el origen.
]]

local Zones = require("../config/Zones")
local Rng = require("./Rng")

export type Block = {
	x: number,
	z: number,
	halfX: number,
	halfZ: number,
	-- Una manzana abierta no tiene colisión (playa, plaza, pantano).
	open: boolean,
	-- Semilla visual para que el cliente decore.
	variant: number,
}

export type Ramp = { x: number, z: number, heading: number }

export type Hazard = { x: number, z: number, radius: number }

export type Layout = {
	zoneId: string,
	half: number,
	spacingX: number,
	spacingZ: number,
	roadWidth: number,
	cellsX: number,
	cellsZ: number,
	blocks: { Block },
	ramps: { Ramp },
	hazards: { Hazard },
}

local CityLayout = {}

CityLayout.rampRadius = 7
-- Zona sin obstáculos alrededor de la largada.
local SPAWN_CLEAR = 90

local function buildBlocks(layout: Layout, openChance: number, rng: Rng.Rng)
	for row = 0, layout.cellsZ - 1 do
		for column = 0, layout.cellsX - 1 do
			table.insert(layout.blocks, {
				x = -layout.half + (column + 0.5) * layout.spacingX,
				z = -layout.half + (row + 0.5) * layout.spacingZ,
				halfX = (layout.spacingX - layout.roadWidth) / 2,
				halfZ = (layout.spacingZ - layout.roadWidth) / 2,
				open = rng.number() < openChance,
				variant = rng.int(1, 100000),
			})
		end
	end
end

-- Un punto sobre una calle y la orientación de esa calle.
function CityLayout.roadPoint(layout: Layout, rng: Rng.Rng): (number, number, number)
	local alongZ = rng.number() < 0.5
	local spacing = if alongZ then layout.spacingX else layout.spacingZ
	local cells = if alongZ then layout.cellsX else layout.cellsZ
	local road = -layout.half + rng.int(0, cells) * spacing
	local along = rng.range(-layout.half + 20, layout.half - 20)
	local offset = rng.range(-layout.roadWidth * 0.3, layout.roadWidth * 0.3)
	if alongZ then
		return road + offset, along, if rng.number() < 0.5 then 0 else math.pi
	end
	return along, road + offset, if rng.number() < 0.5 then math.pi / 2 else -math.pi / 2
end

local function farFromSpawn(layout: Layout, x: number, z: number): boolean
	local spawnX, spawnZ = CityLayout.spawnPoint(layout)
	return (x - spawnX) ^ 2 + (z - spawnZ) ^ 2 > SPAWN_CLEAR ^ 2
end

function CityLayout.spawnPoint(layout: Layout): (number, number, number)
	-- Sobre la calle vertical más cercana al centro, mirando hacia -Z.
	local column = math.floor(layout.cellsX / 2)
	return -layout.half + column * layout.spacingX, 40, 0
end

function CityLayout.generate(zoneId: string): Layout
	local zone = assert(Zones.get(zoneId), "unknown zone")
	local rng = Rng.new(zone.seed)
	local layout: Layout = {
		zoneId = zone.id,
		half = Zones.halfSize,
		spacingX = zone.spacingX,
		spacingZ = zone.spacingZ,
		roadWidth = zone.roadWidth,
		cellsX = math.floor(Zones.halfSize * 2 / zone.spacingX),
		cellsZ = math.floor(Zones.halfSize * 2 / zone.spacingZ),
		blocks = {},
		ramps = {},
		hazards = {},
	}
	buildBlocks(layout, zone.openChance, rng)
	local spawnX = CityLayout.spawnPoint(layout)
	-- Una rampa de bienvenida justo adelante.
	table.insert(layout.ramps, { x = spawnX, z = -110, heading = 0 })
	while #layout.ramps < zone.ramps do
		local x, z, heading = CityLayout.roadPoint(layout, rng)
		if farFromSpawn(layout, x, z) then
			table.insert(layout.ramps, { x = x, z = z, heading = heading })
		end
	end
	while #layout.hazards < zone.hazards do
		local x, z = CityLayout.roadPoint(layout, rng)
		if farFromSpawn(layout, x, z) then
			table.insert(layout.hazards, { x = x, z = z, radius = 4.5 })
		end
	end
	return layout
end

function CityLayout.blockAt(layout: Layout, x: number, z: number): Block?
	local column = math.floor((x + layout.half) / layout.spacingX)
	local row = math.floor((z + layout.half) / layout.spacingZ)
	if column < 0 or row < 0 or column >= layout.cellsX or row >= layout.cellsZ then
		return nil
	end
	return layout.blocks[row * layout.cellsX + column + 1]
end

function CityLayout.nearestRoadX(layout: Layout, x: number): number
	local index =
		math.clamp(math.floor((x + layout.half) / layout.spacingX + 0.5), 0, layout.cellsX)
	return -layout.half + index * layout.spacingX
end

function CityLayout.nearestRoadZ(layout: Layout, z: number): number
	local index =
		math.clamp(math.floor((z + layout.half) / layout.spacingZ + 0.5), 0, layout.cellsZ)
	return -layout.half + index * layout.spacingZ
end

local function pushOutOfBlock(
	block: Block,
	x: number,
	z: number,
	radius: number
): (number, number, number, number)
	local dx, dz = x - block.x, z - block.z
	local insideX = block.halfX - math.abs(dx)
	local insideZ = block.halfZ - math.abs(dz)
	if insideX > 0 and insideZ > 0 then
		-- El centro quedó adentro: sale por el borde más cercano.
		if insideX < insideZ then
			local side = if dx >= 0 then 1 else -1
			return block.x + side * (block.halfX + radius), z, side, 0
		end
		local side = if dz >= 0 then 1 else -1
		return x, block.z + side * (block.halfZ + radius), 0, side
	end
	local closestX = block.x + math.clamp(dx, -block.halfX, block.halfX)
	local closestZ = block.z + math.clamp(dz, -block.halfZ, block.halfZ)
	local awayX, awayZ = x - closestX, z - closestZ
	local distance = math.sqrt(awayX * awayX + awayZ * awayZ)
	if distance >= radius or distance == 0 then
		return x, z, 0, 0
	end
	local nx, nz = awayX / distance, awayZ / distance
	return closestX + nx * radius, closestZ + nz * radius, nx, nz
end

--[[
	Saca un círculo de edificios y bordes. Devuelve la posición corregida y la normal
	del choque (0, 0 si no tocó nada).
]]
function CityLayout.collide(
	layout: Layout,
	x: number,
	z: number,
	radius: number
): (number, number, number, number)
	local nx, nz = 0, 0
	local block = CityLayout.blockAt(layout, x, z)
	if block and not block.open then
		x, z, nx, nz = pushOutOfBlock(block, x, z, radius)
	end
	local limit = layout.half + layout.roadWidth / 2 - radius
	if math.abs(x) > limit then
		nx, nz = if x > 0 then -1 else 1, 0
		x = math.clamp(x, -limit, limit)
	end
	if math.abs(z) > limit then
		nx, nz = 0, if z > 0 then -1 else 1
		z = math.clamp(z, -limit, limit)
	end
	return x, z, nx, nz
end

function CityLayout.rampAt(layout: Layout, x: number, z: number, radius: number): Ramp?
	for _, ramp in layout.ramps do
		if (ramp.x - x) ^ 2 + (ramp.z - z) ^ 2 < radius ^ 2 then
			return ramp
		end
	end
	return nil
end

return CityLayout
