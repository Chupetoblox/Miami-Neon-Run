--!strict
--[[
	La horda: un patrullero más por cada segundo, apilados detrás del auto. El server
	manda cuántos son y cuánta ventaja queda; acá se dibuja con pool y dos niveles de
	detalle, con las luces titilando, y el helicóptero.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.art.Parts)
local PoliceBuilder = require(Shared.art.PoliceBuilder)
local TrackConfig = require(Shared.config.Track)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local ClientNet = require(script.Parent.Parent.net.ClientNet)
local WorldController = require(script.Parent.WorldController)

-- Tope dibujado: el contador sigue subiendo, pero más atrás ya no se ven.
local MAX_VISIBLE = 120
-- Los primeros usan el modelo con detalle.
local DETAILED = 28
local COLUMNS = 5
local COLUMN_WIDTH = 11
local ROW_LENGTH = 13
local FLASH_SECONDS = 0.17
local REAL_LIGHTS = 6

-- Distancia entre el auto y el primer patrullero según la ventaja.
local CLOSE = 7
local FAR = 15

local RED = Color3.fromRGB(255, 25, 60)
local BLUE = Color3.fromRGB(35, 95, 255)
local DIM_RED = Color3.fromRGB(80, 12, 26)
local DIM_BLUE = Color3.fromRGB(14, 28, 82)

-- Los del medio van un poco más atrás para no tapar el auto.
local ORDER = { 1, 5, 2, 4, 3 }
local STAGGER = { 0, 5, 9, 4, 1 }

type Cop = {
	model: Model,
	root: BasePart,
	lightA: BasePart,
	lightB: BasePart,
	x: number,
	back: number,
	phase: number,
}

local PoliceController = {}

PoliceController.name = "PoliceController"
-- Distancia al patrullero más cercano (para la sirena).
PoliceController.nearest = math.huge

local cops: { Cop } = {}
local folder: Folder
local lamps: { Part } = {}
local helicopter: Model? = nil
local helicopterOn = false
local wanted = 0
local gap = 1
local front = FAR
local focus = { x = 0, d = 0 }
local caught = false
local active = false
local flash = false
local flashTimer = 0
local random = Random.new(3)

local function slot(index: number): (number, number)
	local row = (index - 1) // COLUMNS
	local column = ORDER[(index - 1) % COLUMNS + 1]
	local x = (column - (COLUMNS + 1) / 2) * COLUMN_WIDTH + random:NextNumber(-2, 2)
	local back = row * ROW_LENGTH + STAGGER[column] + random:NextNumber(-2, 2)
	return x, back
end

local function create(index: number): Cop
	local kind = if index % 11 == 0 then "swat" elseif index % 4 == 0 then "blocker" else "patrol"
	local model = if index <= DETAILED
		then PoliceBuilder.detailed(kind)
		else PoliceBuilder.simple(kind)
	local x, back = slot(index)
	return {
		model = model,
		root = model.PrimaryPart :: BasePart,
		lightA = model:FindFirstChild("LightA") :: BasePart,
		lightB = model:FindFirstChild("LightB") :: BasePart,
		x = x,
		-- Los nuevos entran desde atrás.
		back = back + 60,
		phase = random:NextNumber(0, math.pi * 2),
	}
end

local function populate()
	local count = math.min(wanted, MAX_VISIBLE)
	-- De a pocos por cuadro para no trabar.
	local added = 0
	for index = 1, count do
		local cop = cops[index]
		if not cop then
			cop = create(index)
			cops[index] = cop
		end
		if not cop.model.Parent then
			cop.model.Parent = folder
			added += 1
			if added >= 3 then
				return
			end
		end
	end
end

local function flashLights(cop: Cop, even: boolean)
	local on = flash == even
	cop.lightA.Color = if on then RED else DIM_RED
	cop.lightB.Color = if on then DIM_BLUE else BLUE
end

local function placeLamps()
	for index, lamp in lamps do
		local cop = cops[index * 2 - 1]
		local light = lamp:FindFirstChildOfClass("PointLight") :: PointLight
		light.Enabled = cop ~= nil and cop.model.Parent ~= nil
		if cop then
			lamp.Position = cop.root.Position + Vector3.new(0, 7, 0)
			light.Color = if (index % 2 == 0) == flash then RED else BLUE
		end
	end
end

local function render(dt: number)
	flashTimer += dt
	local toggled = flashTimer >= FLASH_SECONDS
	if toggled then
		flashTimer = 0
		flash = not flash
	end
	populate()
	local goal = if caught then 6 else CLOSE + (FAR - CLOSE) * gap
	front += (goal - front) * math.min(1, dt * 3)
	local roots: { BasePart } = {}
	local frames: { CFrame } = {}
	local clock = os.clock()
	local limit = TrackConfig.halfWidth + 6
	for index, cop in cops do
		if not cop.model.Parent then
			continue
		end
		local home = ((index - 1) // COLUMNS) * ROW_LENGTH
			+ STAGGER[ORDER[(index - 1) % COLUMNS + 1]]
		cop.back += (home - cop.back) * math.min(1, dt * 1.6)
		local weave = math.sin(clock * 1.7 + cop.phase) * 2.2
		-- La fila de adelante se corre hacia donde va el jugador.
		local pull = if index <= COLUMNS * 2 then 0.35 else 0.12
		local x = math.clamp(cop.x + weave + focus.x * pull, -limit, limit)
		local back = front + cop.back + math.sin(clock * 2.6 + cop.phase) * 1.2
		local position = WorldController.toWorld(x, 0, focus.d - back)
		table.insert(roots, cop.root)
		table.insert(
			frames,
			CFrame.new(position) * CFrame.Angles(0, -math.cos(clock * 1.7 + cop.phase) * 0.07, 0)
		)
		if toggled then
			flashLights(cop, index % 2 == 0)
		end
	end
	if #roots > 0 then
		Workspace:BulkMoveTo(roots, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	PoliceController.nearest = if #roots > 0 then front else math.huge
	placeLamps()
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
	local car = WorldController.toWorld(focus.x, 0, focus.d)
	local sway = Vector3.new(math.sin(clock * 0.7) * 20, 27 + math.sin(clock * 1.9) * 2, -52)
	local body = model.PrimaryPart :: BasePart
	body.CFrame = CFrame.lookAt(car + sway, car + Vector3.new(0, sway.Y - 6, 0))
	local rotor = model:FindFirstChild("Rotor") :: BasePart
	rotor.CFrame = CFrame.new(body.Position + Vector3.new(0, 3.4, 0))
		* CFrame.Angles(0, clock * 28, 0)
end

-- Dónde está el auto del jugador en la avenida.
function PoliceController.setFocus(x: number, d: number)
	focus.x, focus.d = x, d
end

-- Cuando te atrapan, la horda se te tira encima.
function PoliceController.setCaught(value: boolean)
	caught = value
end

function PoliceController.clear()
	active = false
	caught = false
	wanted, gap, front = 0, 1, FAR
	for _, cop in cops do
		cop.model.Parent = nil
		cop.back += 60
	end
	helicopterOn = false
	updateHelicopter()
	for _, lamp in lamps do
		(lamp:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = false
	end
	PoliceController.nearest = math.huge
end

function PoliceController.begin(initial: number)
	PoliceController.clear()
	wanted = initial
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
		Parts.light(lamp, RED, 18, 1.2).Enabled = false
		table.insert(lamps, lamp)
	end
	ClientNet.listen(Remotes.runState, function(state: Payloads.RunState)
		if active then
			wanted = state.cops
			gap = state.gap
			helicopterOn = state.helicopter
		end
	end)
end

function PoliceController.start()
	RunService:BindToRenderStep("Police", Enum.RenderPriority.Camera.Value, function(dt)
		if active then
			render(dt)
			updateHelicopter()
		end
	end)
end

return PoliceController
