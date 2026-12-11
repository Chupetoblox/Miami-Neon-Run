--!strict
-- Distribución del garage social (posiciones en studs).

local Hub = {}

Hub.spawn = { 0, 1, 55 }
Hub.floorSize = { 240, 200 }

-- Un lugar de exhibición por jugador.
Hub.spots = {
	{ -30, -2 },
	{ 30, -2 },
	{ -58, 6 },
	{ 58, 6 },
	{ -66, -38 },
	{ -40, -42 },
	{ -14, -44 },
	{ 14, -44 },
	{ 40, -42 },
	{ 66, -38 },
}

-- Plataforma dorada: segundo auto de quienes tienen VIP Garage.
Hub.vipSpots = {
	{ -92, 40 },
	{ -92, 16 },
	{ -92, -8 },
	{ -92, -32 },
	{ -92, -56 },
	{ 92, 40 },
	{ 92, 16 },
	{ 92, -8 },
	{ 92, -32 },
	{ 92, -56 },
}

Hub.stations = {
	{ id = "drive", position = { 0, 0, 22 }, label = "DRIVE!", color = { 255, 60, 160 } },
	{ id = "garage", position = { -34, 0, 38 }, label = "UPGRADES", color = { 70, 230, 255 } },
	{ id = "shop", position = { 34, 0, 38 }, label = "SHOP", color = { 255, 200, 70 } },
}

return Hub
