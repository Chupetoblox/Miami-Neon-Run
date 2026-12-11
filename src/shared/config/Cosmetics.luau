--!strict
--[[
	Cosméticos: pinturas, underglow, estelas y bocinas. No cambian ninguna stat.
	Unos se compran con plata del juego (cash) y otros con Robux (robux + productId).
]]

export type Slot = "skin" | "underglow" | "trail" | "horn"

export type Cosmetic = {
	id: string,
	slot: Slot,
	name: string,
	cash: number?,
	robux: number?,
	productId: number,
	-- Color principal; para las bocinas es solo el color de la tarjeta.
	color: { number },
	-- Segundo color (pinturas con franja, estelas bicolor).
	accent: { number }?,
	-- Velocidad de reproducción de la bocina.
	pitch: number?,
	-- Incluido en el pase Neon Underglow Pack.
	inUnderglowPack: boolean?,
}

local Cosmetics = {}

Cosmetics.slots = { "skin", "underglow", "trail", "horn" } :: { Slot }

Cosmetics.list = {
	{
		id = "skin_midnight",
		slot = "skin",
		name = "Midnight",
		cash = 4000,
		productId = 0,
		color = { 26, 22, 48 },
		accent = { 80, 255, 236 },
	},
	{
		id = "skin_lime",
		slot = "skin",
		name = "Lime Soda",
		robux = 49,
		productId = 0,
		color = { 170, 255, 60 },
		accent = { 30, 30, 40 },
	},
	{
		id = "skin_sunsetchrome",
		slot = "skin",
		name = "Sunset Chrome",
		robux = 199,
		productId = 0,
		color = { 255, 150, 90 },
		accent = { 255, 60, 170 },
	},
	{
		id = "skin_hologram",
		slot = "skin",
		name = "Hologram",
		robux = 799,
		productId = 0,
		color = { 150, 230, 255 },
		accent = { 230, 150, 255 },
	},
	{
		id = "skin_goldrush",
		slot = "skin",
		name = "Solid Gold",
		robux = 2999,
		productId = 0,
		color = { 255, 200, 50 },
		accent = { 255, 240, 180 },
	},
	{
		id = "glow_cyan",
		slot = "underglow",
		name = "Cyan Glow",
		cash = 2500,
		productId = 0,
		color = { 0, 240, 255 },
		inUnderglowPack = true,
	},
	{
		id = "glow_hotpink",
		slot = "underglow",
		name = "Hot Pink Glow",
		robux = 19,
		productId = 0,
		color = { 255, 40, 160 },
		inUnderglowPack = true,
	},
	{
		id = "glow_violet",
		slot = "underglow",
		name = "Violet Glow",
		robux = 29,
		productId = 0,
		color = { 160, 70, 255 },
		inUnderglowPack = true,
	},
	{
		id = "glow_toxic",
		slot = "underglow",
		name = "Toxic Glow",
		robux = 49,
		productId = 0,
		color = { 90, 255, 70 },
		inUnderglowPack = true,
	},
	{
		id = "trail_neon",
		slot = "trail",
		name = "Neon Streak",
		robux = 79,
		productId = 0,
		color = { 255, 60, 180 },
		accent = { 80, 230, 255 },
	},
	{
		id = "trail_sunset",
		slot = "trail",
		name = "Sunset Trail",
		robux = 149,
		productId = 0,
		color = { 255, 180, 60 },
		accent = { 255, 50, 120 },
	},
	{
		id = "trail_rainbow",
		slot = "trail",
		name = "Aurora Trail",
		robux = 499,
		productId = 0,
		color = { 90, 255, 170 },
		accent = { 170, 80, 255 },
	},
	{
		id = "horn_party",
		slot = "horn",
		name = "Party Horn",
		cash = 1500,
		productId = 0,
		color = { 255, 210, 70 },
		pitch = 1.45,
	},
	{
		id = "horn_deep",
		slot = "horn",
		name = "Big Rig Horn",
		robux = 99,
		productId = 0,
		color = { 255, 120, 60 },
		pitch = 0.65,
	},
	{
		id = "horn_synth",
		slot = "horn",
		name = "Synth Horn",
		robux = 299,
		productId = 0,
		color = { 120, 140, 255 },
		pitch = 1.9,
	},
} :: { Cosmetic }

local byId: { [string]: Cosmetic } = {}
for _, cosmetic in Cosmetics.list do
	byId[cosmetic.id] = cosmetic
end

function Cosmetics.get(id: string): Cosmetic?
	return byId[id]
end

return Cosmetics
