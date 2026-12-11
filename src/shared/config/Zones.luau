--!strict
-- Zonas de Palm Shores. La geometría sale de estos datos (ver logic/CityLayout).

export type Theme = "beach" | "downtown" | "swamp" | "skyway" | "port"

export type Zone = {
	id: string,
	name: string,
	theme: Theme,
	price: number,
	cashMultiplier: number,
	seed: number,
	-- Separación entre calles en cada eje y ancho de calle (studs).
	spacingX: number,
	spacingZ: number,
	roadWidth: number,
	-- Probabilidad de que una manzana sea un espacio abierto.
	openChance: number,
	ramps: number,
	-- Obstáculos que dañan (caimanes, contenedores sueltos).
	hazards: number,
	hazardKind: "gator" | "crate" | "barrier",
	-- Colores de acento de la zona.
	accent: { number },
	secondary: { number },
	ground: { number },
}

local Zones = {}

Zones.starterId = "beach"
-- Mitad del lado de la ciudad jugable.
Zones.halfSize = 640

Zones.list = {
	{
		id = "beach",
		name = "Sunset Beach",
		theme = "beach",
		price = 0,
		cashMultiplier = 1,
		seed = 11,
		spacingX = 160,
		spacingZ = 160,
		roadWidth = 60,
		openChance = 0.4,
		ramps = 14,
		hazards = 8,
		hazardKind = "barrier",
		accent = { 255, 92, 160 },
		secondary = { 70, 230, 255 },
		ground = { 150, 112, 120 },
	},
	{
		id = "downtown",
		name = "Neon Downtown",
		theme = "downtown",
		price = 2500,
		cashMultiplier = 1.5,
		seed = 23,
		spacingX = 128,
		spacingZ = 160,
		roadWidth = 52,
		openChance = 0.12,
		ramps = 12,
		hazards = 12,
		hazardKind = "barrier",
		accent = { 190, 90, 255 },
		secondary = { 255, 70, 190 },
		ground = { 42, 32, 66 },
	},
	{
		id = "swamp",
		name = "Gator Swamps",
		theme = "swamp",
		price = 12000,
		cashMultiplier = 2,
		seed = 37,
		spacingX = 160,
		spacingZ = 160,
		roadWidth = 56,
		openChance = 0.55,
		ramps = 16,
		hazards = 34,
		hazardKind = "gator",
		accent = { 110, 255, 150 },
		secondary = { 255, 200, 80 },
		ground = { 24, 56, 48 },
	},
	{
		id = "skyway",
		name = "Skyway Loop",
		theme = "skyway",
		price = 40000,
		cashMultiplier = 3,
		seed = 41,
		spacingX = 160,
		spacingZ = 320,
		roadWidth = 64,
		openChance = 0.05,
		ramps = 22,
		hazards = 18,
		hazardKind = "barrier",
		accent = { 70, 220, 255 },
		secondary = { 255, 120, 220 },
		ground = { 20, 24, 52 },
	},
	{
		id = "port",
		name = "Cargo Port",
		theme = "port",
		price = 120000,
		cashMultiplier = 4,
		seed = 53,
		spacingX = 128,
		spacingZ = 128,
		roadWidth = 50,
		openChance = 0.3,
		ramps = 18,
		hazards = 30,
		hazardKind = "crate",
		accent = { 255, 150, 60 },
		secondary = { 80, 200, 255 },
		ground = { 48, 46, 58 },
	},
} :: { Zone }

local byId: { [string]: Zone } = {}
for _, zone in Zones.list do
	byId[zone.id] = zone
end

function Zones.get(id: string): Zone?
	return byId[id]
end

return Zones
