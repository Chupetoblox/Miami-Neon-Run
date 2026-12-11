--!strict
-- Zonas de Palm Shores: cada una es una avenida con su paisaje y su multiplicador.

export type Theme = "beach" | "downtown" | "swamp" | "skyway" | "port"

export type Zone = {
	id: string,
	name: string,
	theme: Theme,
	price: number,
	cashMultiplier: number,
	-- Colores de acento de la zona.
	accent: { number },
	secondary: { number },
	ground: { number },
}

local Zones = {}

Zones.starterId = "beach"

Zones.list = {
	{
		id = "beach",
		name = "Sunset Beach",
		theme = "beach",
		price = 0,
		cashMultiplier = 1,
		accent = { 255, 70, 150 },
		secondary = { 60, 225, 255 },
		ground = { 226, 150, 128 },
	},
	{
		id = "downtown",
		name = "Neon Downtown",
		theme = "downtown",
		price = 2500,
		cashMultiplier = 1.5,
		accent = { 190, 90, 255 },
		secondary = { 255, 70, 190 },
		ground = { 52, 40, 80 },
	},
	{
		id = "swamp",
		name = "Gator Swamps",
		theme = "swamp",
		price = 12000,
		cashMultiplier = 2,
		accent = { 110, 255, 150 },
		secondary = { 255, 200, 80 },
		ground = { 28, 72, 58 },
	},
	{
		id = "skyway",
		name = "Skyway Loop",
		theme = "skyway",
		price = 40000,
		cashMultiplier = 3,
		accent = { 70, 220, 255 },
		secondary = { 255, 120, 220 },
		ground = { 40, 46, 92 },
	},
	{
		id = "port",
		name = "Cargo Port",
		theme = "port",
		price = 120000,
		cashMultiplier = 4,
		accent = { 255, 150, 60 },
		secondary = { 80, 200, 255 },
		ground = { 70, 62, 74 },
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
