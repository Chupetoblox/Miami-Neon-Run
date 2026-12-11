--!strict
-- Persecución: cuántos patrulleros hay, cómo escalan y cuánto pegan.

export type Kind = "patrol" | "interceptor" | "blocker" | "swat"

export type KindStats = {
	speedFactor: number,
	damage: number,
	radius: number,
	turnRate: number,
}

local Police = {}

-- Un patrullero nuevo por segundo (la gracia del juego).
Police.spawnInterval = 1
-- Patrulleros que ya están al arrancar, para que la persecución empiece enseguida.
Police.initialCops = 2
-- Tope simulado a la vez: pasado esto se reciclan los más lejanos.
Police.maxActive = 130

Police.baseSpeed = 52
Police.speedPerSecond = 0.42
Police.maxSpeed = 118

-- Distancia de aparición: siempre detrás de la cámara.
Police.spawnDistanceMin = 170
Police.spawnDistanceMax = 250
Police.recycleDistance = 460
-- Más lejos que esto la simulación se simplifica (sin choques ni separación).
Police.fullSimDistance = 170
Police.separationRadius = 8.5

Police.hitCooldown = 1.1
Police.stunSeconds = 1.2

Police.kinds = {
	patrol = { speedFactor = 1, damage = 9, radius = 4.2, turnRate = 2.4 },
	interceptor = { speedFactor = 1.14, damage = 11, radius = 4.2, turnRate = 2.8 },
	blocker = { speedFactor = 0.95, damage = 12, radius = 4.6, turnRate = 2 },
	swat = { speedFactor = 0.86, damage = 22, radius = 6, turnRate = 1.6 },
} :: { [string]: KindStats }

-- Segundos de run a partir de los cuales aparece cada amenaza.
Police.thresholds = {
	interceptor = 15,
	blockade = 30,
	helicopter = 45,
	swat = 60,
	spikes = 75,
}

Police.interceptorShare = 0.28
Police.swatEvery = 12
Police.blockadeEvery = 14
Police.blockadeSize = 3
Police.blockadeAhead = 150
Police.spikesEvery = 11
Police.spikesAhead = 130
Police.spikeDamage = 14
Police.spikeSlowSeconds = 1.8
-- El helicóptero te marca: los patrulleros aceleran mientras está.
Police.helicopterSpeedBonus = 1.06

-- Bloqueo: quieto y rodeado durante este tiempo termina la run.
Police.bustedSpeed = 12
Police.bustedRadius = 17
Police.bustedCount = 3
Police.bustedSeconds = 2.5

Police.nearMissRadius = 13

return Police
