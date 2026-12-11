--!strict
--[[
	Dibuja la persecución que simula el server: patrulleros con pool y dos niveles de
	detalle, luces titilando, helicóptero, clavos y la plata tirada en la calle.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.art.Parts)
local PoliceBuilder = require(Shared.art.PoliceBuilder)
local PoliceConfig = require(Shared.config.Police)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Snapshot = require(Shared.logic.Snapshot)
local ClientNet = require(script.Parent.Parent.net.ClientNet)
local CityBuilder = require(script.Parent.Parent.view.CityBuilder)

-- Más cerca que esto se usa el modelo detallado.
local DETAIL_DISTANCE = 120
local STALE_SECONDS = 0.5
local FLASH_SECONDS = 0.17
local REAL_LIGHTS = 6

local RED = Color3.fromRGB(255, 25, 60)
local BLUE = Color3.fromRGB(35, 95, 255)
local DIM_RED = Color3.fromRGB(80, 12, 26)
local DIM_BLUE = Color3.fromRGB(14, 28, 82)

type Visual = {
	model: Model,
	key: string,
	root: BasePart,
	lightA: BasePart,
	lightB: BasePart,
}

type Cop = {
	kind: string,
	-- Posición que se está mostrando.
	x: number,
	z: number,
	heading: number,
	-- Última posición recibida y velocidad estimada.
	tx: number,
	tz: number,
	th: number,
	vx: number,
	vz: number,
	receivedAt: number,
	visual: Visual?,
}

local PoliceController = {}

PoliceController.name = "PoliceController"
-- Distancia al patrullero más cercano (para la sirena).
PoliceController.nearest = math.huge

local cops: { [number]: Cop } = {}
local pools: { [string]: { Visual } } = {}
local folder: Folder
local pickups: { [number]: Model } = {}
local spikes: { [number]: Model } = {}
local lamps: { Part } = {}
local helicopter: Model? = nil
local helicopterOn = false
local focus = Vector3.zero
local flash = false
local flashTimer = 0
local active = false

local function acquire(kind: string, detailed: boolean): Visual
	local key = `{kind}_{detailed}`
	local pool = pools[key]
	if pool and #pool > 0 then
		local visual = table.remove(pool) :: Visual
		visual.model.Parent = folder
		return visual
	end
	local model = if detailed then PoliceBuilder.detailed(kind) else PoliceBuilder.simple(kind)
	model.Parent = folder
	return {
		model = model,
		key = key,
		root = model.PrimaryPart :: BasePart,
		lightA = model:FindFirstChild("LightA") :: BasePart,
		lightB = model:FindFirstChild("LightB") :: BasePart,
	}
end

local function release(visual: Visual)
	visual.model.Parent = nil
	local pool = pools[visual.key] or {}
	table.insert(pool, visual)
	pools[visual.key] = pool
end

local function remove(id: number)
	local cop = cops[id]
	if cop and cop.visual then
		release(cop.visual)
	end
	cops[id] = nil
end

local function receive(packet: buffer)
	if not active then
		return
	end
	local now = os.clock()
	for _, entry in Snapshot.decode(packet) do
		local cop = cops[entry.id]
		if cop and cop.kind == entry.kind then
			local elapsed = math.max(0.03, now - cop.receivedAt)
			cop.vx = (entry.x - cop.tx) / elapsed
			cop.vz = (entry.z - cop.tz) / elapsed
			cop.tx, cop.tz, cop.th = entry.x, entry.z, entry.heading
			cop.receivedAt = now
		else
			remove(entry.id)
			cops[entry.id] = {
				kind = entry.kind,
				x = entry.x,
				z = entry.z,
				heading = entry.heading,
				tx = entry.x,
				tz = entry.z,
				th = entry.heading,
				vx = 0,
				vz = 0,
				receivedAt = now,
				visual = nil,
			}
		end
	end
end

local function flashLights(visual: Visual)
	visual.lightA.Color = if flash then RED else DIM_RED
	visual.lightB.Color = if flash then DIM_BLUE else BLUE
end

local function updateCop(cop: Cop, now: number, dt: number)
	local age = math.min(0.18, now - cop.receivedAt)
	local blend = math.min(1, dt * 14)
	cop.x += (cop.tx + cop.vx * age - cop.x) * blend
	cop.z += (cop.tz + cop.vz * age - cop.z) * blend
	cop.heading += ((cop.th - cop.heading + math.pi) % (math.pi * 2) - math.pi) * blend
end

-- Pocas luces reales en los más cercanos: alumbran la calle de rojo y azul.
local function placeLamps(closest: { { distance: number, position: Vector3 } })
	table.sort(closest, function(a, b)
		return a.distance < b.distance
	end)
	for index, lamp in lamps do
		local near = closest[index]
		local light = lamp:FindFirstChildOfClass("PointLight") :: PointLight
		light.Enabled = near ~= nil
		if near then
			lamp.Position = near.position + Vector3.new(0, 7, 0)
			light.Color = if (index % 2 == 0) == flash then RED else BLUE
		end
	end
end

local function render(dt: number)
	local now = os.clock()
	flashTimer += dt
	local toggled = flashTimer >= FLASH_SECONDS
	if toggled then
		flashTimer = 0
		flash = not flash
	end
	local roots: { BasePart } = {}
	local frames: { CFrame } = {}
	local closest: { { distance: number, position: Vector3 } } = {}
	PoliceController.nearest = math.huge
	for id, cop in cops do
		if now - cop.receivedAt > STALE_SECONDS then
			remove(id)
			continue
		end
		updateCop(cop, now, dt)
		local position = CityBuilder.origin + Vector3.new(cop.x, 0, cop.z)
		local distance = (position - focus).Magnitude
		PoliceController.nearest = math.min(PoliceController.nearest, distance)
		local detailed = distance < DETAIL_DISTANCE
		local visual = cop.visual
		local created = false
		if not visual or visual.key ~= `{cop.kind}_{detailed}` then
			if visual then
				release(visual)
			end
			visual = acquire(cop.kind, detailed)
			cop.visual = visual
			created = true
		end
		local current = visual :: Visual
		table.insert(roots, current.root)
		table.insert(frames, CFrame.new(position) * CFrame.Angles(0, cop.heading, 0))
		if toggled or created then
			flashLights(current)
		end
		if distance < 110 then
			table.insert(closest, { distance = distance, position = position })
		end
	end
	if #roots > 0 then
		Workspace:BulkMoveTo(roots, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	placeLamps(closest)
end

local function buildHelicopter(): Model
	local model = Instance.new("Model")
	local root = Parts.block(model, {
		size = Vector3.new(6, 5, 11),
		cframe = CFrame.new(),
		color = Color3.fromRGB(24, 28, 50),
		name = "Root",
	})
	model.PrimaryPart = root
	local function add(size: Vector3, offset: CFrame, color: Color3, neon: boolean?)
		local part = Parts.block(model, {
			size = size,
			cframe = offset,
			color = color,
			material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		})
		Parts.attach(root, part)
	end
	add(Vector3.new(1.6, 1.6, 12), CFrame.new(0, 0.8, 11), Color3.fromRGB(230, 234, 255))
	add(Vector3.new(0.5, 4, 2), CFrame.new(0, 2.6, 16.5), Color3.fromRGB(24, 28, 50))
	add(Vector3.new(6.2, 1.2, 5), CFrame.new(0, -0.6, -2), Color3.fromRGB(230, 234, 255))
	add(Vector3.new(1, 0.7, 1), CFrame.new(-3.2, 0, 0), RED, true)
	add(Vector3.new(1, 0.7, 1), CFrame.new(3.2, 0, 0), BLUE, true)
	Parts.block(model, {
		size = Vector3.new(26, 0.25, 1.6),
		cframe = CFrame.new(),
		color = Color3.fromRGB(190, 200, 230),
		transparency = 0.35,
		name = "Rotor",
	})
	local lamp = Instance.new("SpotLight")
	lamp.Face = Enum.NormalId.Bottom
	lamp.Angle = 40
	lamp.Range = 60
	lamp.Brightness = 12
	lamp.Parent = root
	Parts.block(model, {
		size = Vector3.new(0.2, 16, 16),
		cframe = CFrame.new(),
		color = Color3.fromRGB(210, 235, 255),
		material = Enum.Material.Neon,
		transparency = 0.82,
		shape = Enum.PartType.Cylinder,
		name = "Spot",
	})
	return model
end

local function updateHelicopter()
	if not helicopterOn then
		if helicopter then
			helicopter.Parent = nil
		end
		return
	end
	local model = helicopter or buildHelicopter()
	helicopter = model
	model.Parent = folder
	local clock = os.clock()
	local sway = Vector3.new(math.sin(clock * 0.7) * 14, 34 + math.sin(clock * 1.9) * 2, -30)
	local body = model.PrimaryPart :: BasePart
	body.CFrame = CFrame.lookAt(focus + sway, focus + Vector3.new(0, sway.Y, 0))
	local rotor = model:FindFirstChild("Rotor") :: BasePart
	rotor.CFrame = CFrame.new(body.Position + Vector3.new(0, 3.4, 0))
		* CFrame.Angles(0, clock * 28, 0)
	local spot = model:FindFirstChild("Spot") :: BasePart
	spot.CFrame = CFrame.new(focus + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2)
end

local PICKUP_COLORS: { [string]: Color3 } = {
	cash = Color3.fromRGB(90, 255, 130),
	bag = Color3.fromRGB(70, 230, 255),
	case = Color3.fromRGB(255, 200, 40),
}

local function buildPickup(kind: string): Model
	local model = Instance.new("Model")
	local color = PICKUP_COLORS[kind]
	local size = if kind == "cash"
		then Vector3.new(3.2, 1, 2)
		elseif kind == "bag" then Vector3.new(3, 3, 3)
		else Vector3.new(4.4, 3, 1.4)
	local body = Parts.block(model, {
		size = size,
		cframe = CFrame.new(),
		color = color,
		material = Enum.Material.Neon,
		shape = if kind == "bag" then Enum.PartType.Ball else nil,
		name = "Body",
	})
	model.PrimaryPart = body
	if kind == "case" then
		Parts.light(body, color, 18, 3)
		Parts.attach(
			body,
			Parts.neon(
				model,
				Vector3.new(1.8, 0.4, 0.4),
				CFrame.new(0, 1.9, 0),
				Color3.new(1, 1, 1)
			)
		)
	end
	local pillar = Parts.neon(model, Vector3.new(0.35, 9, 0.35), CFrame.new(0, 6, 0), color)
	pillar.Transparency = 0.55
	Parts.attach(body, pillar)
	return model
end

local function buildSpikes(heading: number, position: Vector3): Model
	local model = Instance.new("Model")
	local base = CFrame.new(position) * CFrame.Angles(0, heading, 0)
	Parts.block(model, {
		size = Vector3.new(18, 0.4, 2.6),
		cframe = base * CFrame.new(0, 0.3, 0),
		color = Color3.fromRGB(25, 22, 30),
	})
	for x = -8, 8, 2 do
		Parts.neon(
			model,
			Vector3.new(0.5, 1.4, 0.5),
			base * CFrame.new(x, 1, 0),
			Color3.fromRGB(255, 190, 40)
		)
	end
	model.Parent = folder
	return model
end

local function syncPickups(state: Payloads.RunState)
	local seen: { [number]: boolean } = {}
	for _, pickup in state.pickups do
		seen[pickup.id] = true
		if not pickups[pickup.id] then
			local model = buildPickup(pickup.kind)
			model:PivotTo(CFrame.new(CityBuilder.origin + Vector3.new(pickup.x, 2.4, pickup.z)))
			model.Parent = folder
			pickups[pickup.id] = model
		end
	end
	for id, model in pickups do
		if not seen[id] then
			model:Destroy()
			pickups[id] = nil
		end
	end
end

local function syncSpikes(state: Payloads.RunState)
	local alive: { [number]: boolean } = {}
	for _, spike in state.spikes do
		alive[spike.id] = true
		if not spikes[spike.id] then
			spikes[spike.id] =
				buildSpikes(spike.heading, CityBuilder.origin + Vector3.new(spike.x, 0, spike.z))
		end
	end
	for id, model in spikes do
		if not alive[id] then
			model:Destroy()
			spikes[id] = nil
		end
	end
end

local function spin()
	local turn = CFrame.Angles(0, os.clock() * 2.4, 0)
	for _, model in pickups do
		local body = model.PrimaryPart
		if body then
			body.CFrame = CFrame.new(body.Position) * turn
		end
	end
end

-- Los patrulleros cercanos son sólidos para el auto: así se puede quedar encerrado.
function PoliceController.resolve(
	x: number,
	z: number,
	radius: number
): (number, number, number, number)
	local nx, nz = 0, 0
	for _, cop in cops do
		local stats = PoliceConfig.kinds[cop.kind]
		local reach = stats.radius + radius - 0.8
		local dx, dz = x - cop.x, z - cop.z
		local squared = dx * dx + dz * dz
		if squared < reach * reach and squared > 0.01 then
			local distance = math.sqrt(squared)
			x += dx / distance * (reach - distance)
			z += dz / distance * (reach - distance)
			nx, nz = dx / distance, dz / distance
		end
	end
	return x, z, nx, nz
end

function PoliceController.setFocus(position: Vector3)
	focus = position
end

function PoliceController.count(): number
	local total = 0
	for _ in cops do
		total += 1
	end
	return total
end

function PoliceController.clear()
	active = false
	for id in cops do
		remove(id)
	end
	for _, model in pickups do
		model:Destroy()
	end
	for _, model in spikes do
		model:Destroy()
	end
	table.clear(pickups)
	table.clear(spikes)
	helicopterOn = false
	updateHelicopter()
	for _, lamp in lamps do
		(lamp:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = false
	end
	PoliceController.nearest = math.huge
end

function PoliceController.begin()
	PoliceController.clear()
	active = true
end

function PoliceController.init()
	folder = Instance.new("Folder")
	folder.Name = "Chase"
	folder.Parent = Workspace
	for _ = 1, REAL_LIGHTS do
		local lamp = Parts.block(
			folder,
			{ size = Vector3.one, cframe = CFrame.new(), color = RED, transparency = 1 }
		)
		Parts.light(lamp, RED, 30, 3).Enabled = false
		table.insert(lamps, lamp)
	end
	ClientNet.listen(Remotes.snapshot, receive)
	ClientNet.listen(Remotes.runState, function(state: Payloads.RunState)
		if active then
			helicopterOn = state.helicopter
			syncPickups(state)
			syncSpikes(state)
		end
	end)
end

function PoliceController.start()
	RunService:BindToRenderStep("Police", Enum.RenderPriority.Camera.Value - 2, function(dt)
		if active then
			render(dt)
			updateHelicopter()
			spin()
		end
	end)
end

return PoliceController
