--!strict
-- Reglas de una run: plata, combo, daño y ritmo de red.

local Run = {}

Run.carRadius = 4
-- Frecuencias de red (veces por segundo).
Run.reportRate = 20
Run.snapshotRate = 15
Run.stateRate = 5

-- Plata por sobrevivir.
Run.cashPerSecond = 4
Run.cashPerSecondGrowth = 0.06

Run.pickups = {
	{ kind = "cash", value = 15, weight = 80 },
	{ kind = "bag", value = 60, weight = 17 },
	{ kind = "case", value = 300, weight = 3 },
}
Run.pickupCount = 36
Run.pickupSpawnRadius = 230
Run.pickupDespawnRadius = 330

Run.nearMissCash = 20
Run.jumpCash = 40
Run.driftCashPerSecond = 18

-- Combo: cada hazaña suma 1; chocar lo corta.
Run.comboStep = 0.15
Run.comboMax = 5
Run.comboTimeout = 7

Run.invulnerableSeconds = 0.6
-- Daño por estrellarse contra un edificio, por encima de una velocidad mínima.
Run.wallDamageSpeed = 45
Run.wallDamagePerSpeed = 0.16
Run.hazardDamage = 10
Run.hazardCooldown = 1

-- Gracia inicial para que nadie pierda en los primeros segundos.
Run.graceSeconds = 3
-- Cuánto espera el server una respuesta a la oferta de Continue.
Run.continueWindowSeconds = 9
Run.reviveClearRadius = 130
Run.reviveInvulnerableSeconds = 3

-- Anti exploit del reporte de posición.
Run.speedTolerance = 1.3
Run.distanceSlack = 14
Run.maxStrikes = 25

return Run
