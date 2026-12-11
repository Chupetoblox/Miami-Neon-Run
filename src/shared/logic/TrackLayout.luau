--!strict
--[[
	Genera la avenida a partir de una semilla: server y cliente obtienen exactamente
	los mismos obstáculos y premios sin mandarse nada por la red.
	"x" es el costado (positivo a la derecha) y "d" la distancia recorrida.
	Siempre queda al menos un carril libre y alcanzable desde la fila anterior.
]]

local PowerUps = require("../config/PowerUps")
local Config = require("../config/Track")
local Rng = require("./Rng")

export type Obstacle = {
	id: number,
	kind: string,
	x: number,
	d: number,
	halfWidth: number,
	halfLength: number,
}

export type Pickup = { id: number, kind: string, value: number, x: number, d: number }

export type Ramp = { id: number, x: number, d: number }

export type Chunk = {
	index: number,
	obstacles: { Obstacle },
	pickups: { Pickup },
	ramps: { Ramp },
}

export type Layout = { seed: number, chunks: { [number]: Chunk } }

local TrackLayout = {}

local MODULUS = 2147483646

function TrackLayout.new(seed: number): Layout
	return { seed = seed % MODULUS, chunks = {} }
end

function TrackLayout.laneX(lane: number): number
	return (lane - (Config.laneCount + 1) / 2) * Config.laneWidth
end

local function random(layout: Layout, salt: number): Rng.Rng
	local rng = Rng.new((layout.seed + salt * 7919 + 17) % MODULUS + 1)
	-- Semillas vecinas arrancan parecidas: se descartan los primeros valores.
	for _ = 1, 3 do
		rng.number()
	end
	return rng
end

-- Carril libre en el borde de cada tramo, para que los tramos empalmen.
local function anchorLane(layout: Layout, index: number): number
	return random(layout, index * 2 + 1).int(1, Config.laneCount)
end

local function difficulty(d: number): number
	return math.clamp(d / Config.hardDistance, 0, 1)
end

local function pickKind(rng: Rng.Rng, d: number): string
	local total = 0
	for _, kind in Config.obstacleOrder do
		local info = Config.obstacles[kind]
		if d >= info.from then
			total += info.weight
		end
	end
	local roll = rng.range(0, total)
	for _, kind in Config.obstacleOrder do
		local info = Config.obstacles[kind]
		if d >= info.from then
			roll -= info.weight
			if roll <= 0 then
				return kind
			end
		end
	end
	return Config.obstacleOrder[1]
end

local function blockedCount(rng: Rng.Rng, d: number): number
	local hard = difficulty(d)
	local count = 1
	if rng.number() < Config.doubleChance * (0.4 + hard * 0.6) then
		count = 2
		if rng.number() < Config.tripleChance * hard then
			count = 3
		end
	end
	return math.min(count, Config.laneCount - 1)
end

local function addRow(chunk: Chunk, rng: Rng.Rng, d: number, free: number, nextId: () -> number)
	local candidates = {}
	for lane = 1, Config.laneCount do
		if lane ~= free then
			table.insert(candidates, lane)
		end
	end
	for _ = 1, blockedCount(rng, d) do
		local lane = table.remove(candidates, rng.int(1, #candidates)) :: number
		local kind = pickKind(rng, d)
		local info = Config.obstacles[kind]
		table.insert(chunk.obstacles, {
			id = nextId(),
			kind = kind,
			x = TrackLayout.laneX(lane),
			d = d,
			halfWidth = info.halfWidth,
			halfLength = info.halfLength,
		})
	end
end

-- Premios en el carril libre, antes de la fila: marcan por dónde pasar.
local function addPickups(chunk: Chunk, rng: Rng.Rng, d: number, free: number, nextId: () -> number)
	local x = TrackLayout.laneX(free)
	if d >= Config.safeDistance and rng.number() < PowerUps.chance then
		local kind = PowerUps.order[rng.int(1, #PowerUps.order)]
		table.insert(chunk.pickups, { id = nextId(), kind = kind, value = 0, x = x, d = d - 22 })
		return
	end
	local roll = rng.number()
	if roll < Config.caseChance then
		table.insert(
			chunk.pickups,
			{ id = nextId(), kind = "case", value = Config.caseValue, x = x, d = d - 14 }
		)
	elseif roll < Config.caseChance + Config.bagChance then
		table.insert(
			chunk.pickups,
			{ id = nextId(), kind = "bag", value = Config.bagValue, x = x, d = d - 14 }
		)
	elseif rng.number() < Config.coinChance then
		for coin = 1, Config.coinsPerLine do
			table.insert(chunk.pickups, {
				id = nextId(),
				kind = "cash",
				value = Config.coinValue,
				x = x,
				d = d - coin * Config.coinSpacing,
			})
		end
	end
end

local function generate(layout: Layout, index: number): Chunk
	local chunk: Chunk = { index = index, obstacles = {}, pickups = {}, ramps = {} }
	local rng = random(layout, index * 2 + 2)
	local counter = 0
	local function nextId(): number
		counter += 1
		return index * 1000 + counter
	end
	local start = index * Config.chunkLength
	local spacing = Config.rowSpacingStart
		+ (Config.rowSpacingEnd - Config.rowSpacingStart) * difficulty(start)
	local rows = math.max(1, math.floor(Config.chunkLength / spacing))
	local step = Config.chunkLength / rows
	local free = anchorLane(layout, index)
	local target = anchorLane(layout, index + 1)
	for row = 1, rows do
		local d = start + (row - 0.5) * step
		-- El carril libre se corre de a uno hacia el del próximo tramo.
		local remaining = rows - row + 1
		if free ~= target and (math.abs(target - free) >= remaining or rng.number() < 0.5) then
			free += math.sign(target - free)
		end
		if d >= Config.safeDistance then
			addRow(chunk, rng, d, free, nextId)
			if rng.number() < Config.rampChance then
				table.insert(
					chunk.ramps,
					{ id = nextId(), x = TrackLayout.laneX(free), d = d - step * 0.45 }
				)
			end
		end
		addPickups(chunk, rng, d, free, nextId)
	end
	return chunk
end

function TrackLayout.chunk(layout: Layout, index: number): Chunk
	local chunk = layout.chunks[index]
	if not chunk then
		chunk = generate(layout, index)
		layout.chunks[index] = chunk
	end
	return chunk :: Chunk
end

-- Recorre los tramos que tocan el intervalo de distancia.
function TrackLayout.each(layout: Layout, from: number, to: number, visit: (Chunk) -> ())
	local first = math.max(0, math.floor(from / Config.chunkLength))
	local last = math.max(0, math.floor(to / Config.chunkLength))
	for index = first, last do
		visit(TrackLayout.chunk(layout, index))
	end
end

-- Olvida los tramos que ya quedaron muy atrás.
function TrackLayout.forget(layout: Layout, before: number)
	local limit = math.floor(before / Config.chunkLength) - 1
	for index in layout.chunks do
		if index < limit then
			layout.chunks[index] = nil
		end
	end
end

return TrackLayout
