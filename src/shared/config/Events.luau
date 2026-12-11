--!strict
-- Eventos de la ciudad: rotan solos y valen para todo el server.

export type Event = {
	id: "clear" | "storm" | "neonNight",
	name: string,
	banner: string,
	cashMultiplier: number,
	gripMultiplier: number,
	seconds: number,
}

local Events = {}

Events.list = {
	{
		id = "clear",
		name = "Sunset",
		banner = "",
		cashMultiplier = 1,
		gripMultiplier = 1,
		seconds = 240,
	},
	{
		id = "storm",
		name = "Tropical Storm",
		banner = "TROPICAL STORM · slippery roads · 1.5x cash",
		cashMultiplier = 1.5,
		gripMultiplier = 0.65,
		seconds = 120,
	},
	{
		id = "clear",
		name = "Sunset",
		banner = "",
		cashMultiplier = 1,
		gripMultiplier = 1,
		seconds = 240,
	},
	{
		id = "neonNight",
		name = "Neon Night",
		banner = "NEON NIGHT · 2x cash",
		cashMultiplier = 2,
		gripMultiplier = 1,
		seconds = 120,
	},
} :: { Event }

return Events
