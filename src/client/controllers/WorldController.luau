--!strict
-- Mantiene en caché las ciudades ya construidas y muestra la que se está usando.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLayout = require(Shared.logic.CityLayout)
local CityBuilder = require(script.Parent.Parent.view.CityBuilder)

local WorldController = {}

WorldController.name = "WorldController"

type City = { layout: CityLayout.Layout, folder: Folder }

local cities: { [string]: City } = {}
local building: { [string]: boolean } = {}
local shown: City? = nil

local function load(zoneId: string): City
	while building[zoneId] do
		task.wait()
	end
	local city = cities[zoneId]
	if not city then
		building[zoneId] = true
		local layout = CityLayout.generate(zoneId)
		city = { layout = layout, folder = CityBuilder.build(layout) }
		cities[zoneId] = city
		building[zoneId] = nil
	end
	return city :: City
end

-- Construye por adelantado para que la primera run arranque al instante.
function WorldController.preload(zoneId: string)
	task.spawn(load, zoneId)
end

-- Muestra la zona (la construye si hace falta) y devuelve su layout.
function WorldController.show(zoneId: string): CityLayout.Layout
	local city = load(zoneId)
	if shown ~= city then
		if shown then
			shown.folder.Parent = nil
		end
		shown = city
		city.folder.Parent = Workspace
	end
	return city.layout
end

return WorldController
