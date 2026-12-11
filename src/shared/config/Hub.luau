--!strict
-- Distribución del garage social (posiciones en studs).

local Hub = {}

Hub.spawn = { 0, 1, 55 }
Hub.floorSize = { 240, 200 }

-- Un lugar de exhibición por jugador, a los costados del spawn.
Hub.spots = {
	{ -52, 44 },
	{ 52, 44 },
	{ -70, 34 },
	{ 70, 34 },
	{ -66, 60 },
	{ 66, 60 },
	{ -86, 50 },
	{ 86, 50 },
	{ -88, 24 },
	{ 88, 24 },
}

-- Vidriera con todos los autos: un arco frente al spawn, del más barato al más caro
-- desde el centro hacia afuera.
Hub.showroom = {
	center = { 0, 55 },
	radius = 64,
	angles = { -8, 8, -23, 23, -38, 38, -53, 53 },
}

-- Plataforma dorada: segundo auto de quienes tienen VIP Garage.
Hub.vipSpots = {
	{ -92, 2 },
	{ -92, -18 },
	{ -92, -38 },
	{ -92, -58 },
	{ -72, -62 },
	{ 92, 2 },
	{ 92, -18 },
	{ 92, -38 },
	{ 92, -58 },
	{ 72, -62 },
}

Hub.stations = {
	{ id = "drive", position = { 0, 0, 22 }, label = "DRIVE!", color = { 255, 60, 160 } },
	{ id = "garage", position = { -34, 0, 38 }, label = "UPGRADES", color = { 70, 230, 255 } },
	{ id = "shop", position = { 34, 0, 38 }, label = "SHOP", color = { 255, 200, 70 } },
}

return Hub
