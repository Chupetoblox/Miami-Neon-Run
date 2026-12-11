--!strict
-- La avenida de la huida: carriles, obstáculos y plata. Distancias en studs.

export type Obstacle = {
	halfWidth: number,
	halfLength: number,
	damage: number,
	-- Cuánto te descuenta de ventaja sobre la policía.
	gapLoss: number,
	-- Distancia recorrida a partir de la cual aparece.
	from: number,
	weight: number,
}

local Track = {}

Track.laneCount = 4
Track.laneWidth = 13
Track.halfWidth = Track.laneCount * Track.laneWidth / 2

-- La pista se genera en tramos de este largo.
Track.chunkLength = 240
-- Metros iniciales sin obstáculos.
Track.safeDistance = 260

-- Separación entre filas de obstáculos: se va cerrando hasta llegar al mínimo.
Track.rowSpacingStart = 130
Track.rowSpacingEnd = 95
Track.hardDistance = 8000
-- Chance de que una fila bloquee dos o tres carriles (crece con la distancia).
Track.doubleChance = 0.55
Track.tripleChance = 0.3

Track.obstacles = {
	traffic = { halfWidth = 3.4, halfLength = 6, damage = 18, gapLoss = 40, from = 0, weight = 50 },
	barrier = {
		halfWidth = 4.8,
		halfLength = 1.4,
		damage = 12,
		gapLoss = 34,
		from = 0,
		weight = 30,
	},
	truck = { halfWidth = 4.2, halfLength = 13, damage = 28, gapLoss = 52, from = 900, weight = 16 },
	roadblock = {
		halfWidth = 5.2,
		halfLength = 3,
		damage = 22,
		gapLoss = 46,
		from = 2200,
		weight = 22,
	},
	spikes = {
		halfWidth = 5.4,
		halfLength = 2,
		damage = 10,
		gapLoss = 44,
		from = 4200,
		weight = 14,
	},
} :: { [string]: Obstacle }

-- Orden fijo para que server y cliente sorteen igual.
Track.obstacleOrder = { "traffic", "barrier", "truck", "roadblock", "spikes" }

-- Rampas: ocupan un carril libre y no hacen daño.
Track.rampChance = 0.14
Track.rampHalfWidth = 5
Track.rampHalfLength = 5

Track.coinsPerLine = 4
Track.coinSpacing = 9
Track.coinChance = 0.75
Track.bagChance = 0.08
Track.caseChance = 0.015
Track.coinValue = 5
Track.bagValue = 45
Track.caseValue = 220

return Track
