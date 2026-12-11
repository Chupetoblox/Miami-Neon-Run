--!strict
--[[
	La vidriera del garage: todos los autos del juego en exposición. Los que faltan se
	ven solo como silueta negra, para dar ganas de desbloquearlos. Es local porque cada
	jugador tiene los suyos.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared.art.CarBuilder)
local Parts = require(Shared.art.Parts)
local Cars = require(Shared.config.Cars)
local Hub = require(Shared.config.Hub)
local Zones = require(Shared.config.Zones)
local Payloads = require(Shared.net.Payloads)
local Format = require(Shared.util.Format)
local ProfileController = require(script.Parent.ProfileController)

local rgb = Color3.fromRGB

local RARITY_COLORS: { [Cars.Rarity]: Color3 } = {
	Common = rgb(90, 220, 255),
	Uncommon = rgb(110, 255, 150),
	Rare = rgb(90, 140, 255),
	Epic = rgb(200, 100, 255),
	Legendary = rgb(255, 200, 60),
	Secret = rgb(255, 60, 110),
}

local SILHOUETTE = rgb(0, 0, 0)
local PEDESTAL = rgb(24, 16, 44)
local PEDESTAL_HEIGHT = 1.4

local ShowroomController = {}

ShowroomController.name = "ShowroomController"

local folder: Folder
local exhibits: { [string]: { model: Model, owned: boolean } } = {}

-- Posición en el arco, mirando hacia el spawn.
local function placement(index: number): CFrame
	local layout = Hub.showroom
	local angle = math.rad(layout.angles[index])
	local center = Vector3.new(layout.center[1], 0, layout.center[2])
	local position = center + Vector3.new(math.sin(angle), 0, -math.cos(angle)) * layout.radius
	return CFrame.lookAt(position, center)
end

local function disc(
	parent: Instance,
	at: CFrame,
	diameter: number,
	height: number,
	color: Color3
): Part
	return Parts.block(parent, {
		size = Vector3.new(height, diameter, diameter),
		cframe = at * CFrame.Angles(0, 0, math.pi / 2),
		color = color,
		shape = Enum.PartType.Cylinder,
	})
end

-- Pedestal con aro de neón y un panel de luz atrás que recorta la silueta.
local function stage(parent: Instance, at: CFrame, color: Color3)
	disc(parent, at * CFrame.new(0, PEDESTAL_HEIGHT / 2, 0), 15, PEDESTAL_HEIGHT, PEDESTAL)
	local ring = disc(parent, at * CFrame.new(0, PEDESTAL_HEIGHT - 0.3, 0), 15.6, 0.3, color)
	ring.Material = Enum.Material.Neon
	local back = at * CFrame.new(0, 6, 7.5)
	local panel = Parts.block(parent, {
		size = Vector3.new(15, 10, 0.5),
		cframe = back,
		color = color:Lerp(Color3.new(1, 1, 1), 0.15),
		material = Enum.Material.Neon,
		transparency = 0.35,
	})
	Parts.light(panel, color, 18, 1)
	for _, y in { -5.3, 5.3 } do
		Parts.neon(parent, Vector3.new(16, 0.4, 0.7), back * CFrame.new(0, y, 0), color)
	end
end

local function blackOut(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Color = SILHOUETTE
			item.Material = Enum.Material.SmoothPlastic
			item.Reflectance = 0
		elseif item:IsA("Light") then
			item:Destroy()
		end
	end
end

local function caption(car: Cars.Car, owned: boolean): string
	if owned then
		return `{car.name}\nUNLOCKED`
	end
	local unlock = car.unlock
	if unlock then
		local zone = Zones.get(unlock.zone)
		return `SECRET ???\nSurvive {Format.clock(unlock.seconds)} in {if zone
			then zone.name
			else unlock.zone}`
	end
	return `???\n{Format.cash(car.price)}`
end

local function label(parent: BasePart, text: string, color: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(15, 4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 12.5, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 200
	gui.Parent = parent
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.Font = Enum.Font.GothamBlack
	textLabel.Text = text
	textLabel.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.4)
	textLabel.TextStrokeTransparency = 0
	textLabel.TextScaled = true
	textLabel.Parent = gui
end

local function prompt(parent: BasePart, text: string)
	local created = Instance.new("ProximityPrompt")
	created.ActionText = text
	created.HoldDuration = 0
	created.MaxActivationDistance = 14
	created.RequiresLineOfSight = false
	created:SetAttribute("Station", "cars")
	created.Parent = parent
end

local function exhibit(car: Cars.Car, at: CFrame, owned: boolean): Model
	local container = Instance.new("Model")
	container.Name = car.id
	local color = RARITY_COLORS[car.rarity]
	stage(container, at, color)
	local model = CarBuilder.build(car.id, {})
	-- De tres cuartos se reconoce mejor la forma.
	model:PivotTo(at * CFrame.new(0, PEDESTAL_HEIGHT, 0) * CFrame.Angles(0, math.rad(62), 0))
	if not owned then
		blackOut(model)
	end
	model.Parent = container
	local root = model.PrimaryPart :: BasePart
	label(root, caption(car, owned), color)
	prompt(root, if owned then "See my cars" else "How to unlock")
	return container
end

local function refresh(profile: Payloads.Profile)
	for index, car in Cars.list do
		local owned = profile.data.cars[car.id] ~= nil
		local current = exhibits[car.id]
		if not current or current.owned ~= owned then
			if current then
				current.model:Destroy()
			end
			local model = exhibit(car, placement(index), owned)
			model.Parent = folder
			exhibits[car.id] = { model = model, owned = owned }
		end
	end
end

function ShowroomController.init()
	folder = Instance.new("Folder")
	folder.Name = "Showroom"
	folder.Parent = Workspace
	ProfileController.changed.connect(refresh)
end

function ShowroomController.start()
	local profile = ProfileController.get()
	if profile then
		refresh(profile)
	end
end

return ShowroomController
