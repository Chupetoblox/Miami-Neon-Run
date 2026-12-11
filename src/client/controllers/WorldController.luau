--!strict
--[[
	Arma la avenida alrededor del auto: recicla tramos de paisaje y pone los
	obstáculos y premios que dicta la semilla de la run.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrackConfig = require(Shared.config.Track)
local Contact = require(Shared.logic.Contact)
local TrackLayout = require(Shared.logic.TrackLayout)
local Horizon = require(script.Parent.Parent.view.Horizon)
local ObstacleBuilder = require(script.Parent.Parent.view.ObstacleBuilder)
local RoadBuilder = require(script.Parent.Parent.view.RoadBuilder)

-- Tiene que ser mayor que los tramos visibles a la vez.
local VARIANTS = 10
-- Lejos, para que los edificios no aparezcan de golpe.
local CHUNKS_AHEAD = 7
local CHUNKS_BEHIND = 1

local WorldController = {}

WorldController.name = "WorldController"
-- La avenida avanza sin fin hacia -Z, así que se separa del garage de costado (en X):
-- si estuviera alineada con él, tarde o temprano lo cruzaría.
WorldController.origin = Vector3.new(20000, 0, 0)

type Segment = {
	scenery: Model,
	items: Folder,
	pickups: { [number]: Part },
}

local folder: Folder
local scenery: { [string]: Model } = {}
local segments: { [number]: Segment } = {}
local layout: TrackLayout.Layout? = nil
local zone = ""

function WorldController.toWorld(x: number, y: number, d: number): Vector3
	return WorldController.origin + Vector3.new(x, y, -d)
end

local function sceneryFor(variant: number): Model
	local key = `{zone}_{variant}`
	local model = scenery[key]
	if not model then
		model = RoadBuilder.build(zone, variant)
		scenery[key] = model
	end
	return model :: Model
end

local function fill(chunk: TrackLayout.Chunk): (Folder, { [number]: Part })
	local items = Instance.new("Folder")
	items.Name = `Items{chunk.index}`
	for _, obstacle in chunk.obstacles do
		local at = CFrame.new(WorldController.toWorld(obstacle.x, 0, obstacle.d))
		ObstacleBuilder.obstacle(obstacle.kind, at, obstacle.id).Parent = items
	end
	for _, ramp in chunk.ramps do
		ObstacleBuilder.ramp(CFrame.new(WorldController.toWorld(ramp.x, 0, ramp.d))).Parent = items
	end
	local pickups: { [number]: Part } = {}
	for _, pickup in chunk.pickups do
		local body =
			ObstacleBuilder.pickup(pickup.kind, WorldController.toWorld(pickup.x, 2.4, pickup.d))
		body.Parent = items
		pickups[pickup.id] = body
	end
	return items, pickups
end

local function addSegment(current: TrackLayout.Layout, index: number)
	-- La variante depende del índice: dos tramos visibles nunca comparten modelo.
	local model = sceneryFor(index % VARIANTS)
	local start = WorldController.toWorld(0, 0, index * TrackConfig.chunkLength)
	model:PivotTo(CFrame.new(start))
	model.Parent = folder
	-- El tramo -1 es solo paisaje detrás de la largada.
	local items, pickups = Instance.new("Folder"), {}
	if index >= 0 then
		items, pickups = fill(TrackLayout.chunk(current, index))
	end
	items.Parent = folder
	segments[index] = { scenery = model, items = items, pickups = pickups }
end

local function removeSegment(index: number)
	local segment = segments[index]
	if segment then
		segment.scenery.Parent = nil
		segment.items:Destroy()
		segments[index] = nil
	end
end

local function window(d: number): (number, number)
	local current = math.floor(d / TrackConfig.chunkLength)
	return current - CHUNKS_BEHIND, current + CHUNKS_AHEAD
end

-- Mantiene construido lo que se ve. Agrega a lo sumo un tramo por cuadro.
function WorldController.update(d: number)
	local current = layout
	if not current then
		return
	end
	local first, last = window(d)
	for index in segments do
		if index < first or index > last then
			removeSegment(index)
		end
	end
	for index = first, last do
		if not segments[index] then
			addSegment(current, index)
			break
		end
	end
	Horizon.show(WorldController.toWorld(0, 0, d))
end

-- Esconde los premios que el auto ya alcanzó y devuelve cuáles fueron.
function WorldController.collect(sweep: Contact.Sweep, magnet: number): { TrackLayout.Pickup }
	local collected = {}
	local current = layout
	if not current then
		return collected
	end
	for _, pickup in Contact.pickups(current, sweep, magnet) do
		local segment = segments[pickup.d // TrackConfig.chunkLength]
		local body = segment and segment.pickups[pickup.id]
		if segment and body then
			body:Destroy()
			segment.pickups[pickup.id] = nil
			table.insert(collected, pickup)
		end
	end
	return collected
end

function WorldController.spin(clock: number)
	local turn = CFrame.Angles(0, clock * 3, 0)
	for _, segment in segments do
		for _, body in segment.pickups do
			body.CFrame = CFrame.new(body.Position) * turn
		end
	end
end

function WorldController.clear()
	for index in segments do
		removeSegment(index)
	end
	layout = nil
	Horizon.hide()
end

-- Empieza una avenida nueva y deja armado el primer pantallazo.
function WorldController.begin(zoneId: string, seed: number): TrackLayout.Layout
	WorldController.clear()
	zone = zoneId
	local created = TrackLayout.new(seed)
	layout = created
	local first, last = window(0)
	for index = first, last do
		addSegment(created, index)
	end
	Horizon.show(WorldController.toWorld(0, 0, 0))
	return created
end

-- Construye el paisaje por adelantado para que la primera run arranque al instante.
function WorldController.preload(zoneId: string)
	task.spawn(function()
		for variant = 0, VARIANTS - 1 do
			if zone ~= "" and zone ~= zoneId then
				return
			end
			zone = zoneId
			sceneryFor(variant)
			task.wait()
		end
	end)
end

function WorldController.init()
	folder = Instance.new("Folder")
	folder.Name = "Avenue"
	folder.Parent = Workspace
end

return WorldController
