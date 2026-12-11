--!strict
-- Autos del juego: stats base, rareza, precio, perk y paleta. Solo datos.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Secret"
export type PerkKind = "none" | "cash" | "armor" | "nitro" | "magnet" | "nearMiss" | "drift"
export type BodyStyle =
	"sedan"
	| "hatch"
	| "muscle"
	| "coupe"
	| "sport"
	| "super"
	| "hyper"
	| "truck"

export type Car = {
	id: string,
	name: string,
	rarity: Rarity,
	price: number,
	-- Un auto secreto no se compra: se gana sobreviviendo en una zona.
	unlock: { zone: string, seconds: number }?,
	topSpeed: number,
	acceleration: number,
	handling: number,
	nitro: number,
	armor: number,
	magnet: number,
	perk: { kind: PerkKind, value: number, label: string },
	body: BodyStyle,
	color: { number },
	-- Dinero por hora que aporta mientras el jugador no está.
	rentPerHour: number,
}

local Cars = {}

Cars.starterId = "sunny"

Cars.list = {
	{
		id = "sunny",
		name = "Sunny Sedan",
		rarity = "Common",
		price = 0,
		topSpeed = 82,
		acceleration = 46,
		handling = 2.5,
		nitro = 2,
		armor = 100,
		magnet = 9,
		perk = { kind = "none", value = 0, label = "Trusty starter" },
		body = "sedan",
		color = { 255, 96, 168 },
		rentPerHour = 60,
	},
	{
		id = "pelican",
		name = "Pelican Hatch",
		rarity = "Common",
		price = 1500,
		topSpeed = 86,
		acceleration = 58,
		handling = 2.9,
		nitro = 2.2,
		armor = 90,
		magnet = 13,
		perk = { kind = "magnet", value = 0.3, label = "+30% cash magnet" },
		body = "hatch",
		color = { 64, 224, 208 },
		rentPerHour = 120,
	},
	{
		id = "brute",
		name = "Brute V8",
		rarity = "Uncommon",
		price = 6000,
		topSpeed = 96,
		acceleration = 56,
		handling = 2.4,
		nitro = 2.4,
		armor = 150,
		magnet = 10,
		perk = { kind = "armor", value = 0.2, label = "-20% crash damage" },
		body = "muscle",
		color = { 255, 122, 48 },
		rentPerHour = 260,
	},
	{
		id = "coral",
		name = "Coral Coupe",
		rarity = "Rare",
		price = 18000,
		topSpeed = 106,
		acceleration = 66,
		handling = 3.1,
		nitro = 2.6,
		armor = 120,
		magnet = 11,
		perk = { kind = "drift", value = 1, label = "2x drift cash" },
		body = "coupe",
		color = { 255, 84, 112 },
		rentPerHour = 520,
	},
	{
		id = "riptide",
		name = "Riptide GT",
		rarity = "Rare",
		price = 45000,
		topSpeed = 116,
		acceleration = 72,
		handling = 3,
		nitro = 3,
		armor = 130,
		magnet = 12,
		perk = { kind = "nitro", value = 0.35, label = "+35% nitro recharge" },
		body = "sport",
		color = { 52, 160, 255 },
		rentPerHour = 900,
	},
	{
		id = "mirage",
		name = "Mirage S",
		rarity = "Epic",
		price = 120000,
		topSpeed = 130,
		acceleration = 82,
		handling = 3.2,
		nitro = 3.2,
		armor = 150,
		magnet = 13,
		perk = { kind = "nearMiss", value = 0.75, label = "+75% near-miss cash" },
		body = "super",
		color = { 186, 104, 255 },
		rentPerHour = 1800,
	},
	{
		id = "phantom",
		name = "Neon Phantom",
		rarity = "Legendary",
		price = 400000,
		topSpeed = 146,
		acceleration = 94,
		handling = 3.4,
		nitro = 3.6,
		armor = 180,
		magnet = 16,
		perk = { kind = "cash", value = 0.5, label = "+50% all cash" },
		body = "hyper",
		color = { 80, 255, 236 },
		rentPerHour = 4000,
	},
	{
		id = "gatorking",
		name = "Gator King",
		rarity = "Secret",
		price = 0,
		unlock = { zone = "swamp", seconds = 120 },
		topSpeed = 124,
		acceleration = 80,
		handling = 3,
		nitro = 3,
		armor = 260,
		magnet = 15,
		perk = { kind = "armor", value = 0.35, label = "-35% crash damage" },
		body = "truck",
		color = { 120, 230, 90 },
		rentPerHour = 2400,
	},
} :: { Car }

local byId: { [string]: Car } = {}
for _, car in Cars.list do
	byId[car.id] = car
end

function Cars.get(id: string): Car?
	return byId[id]
end

return Cars
