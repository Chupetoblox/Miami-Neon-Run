--!strict
-- Reglas de una run: velocidad, plata, combo, daño, persecución y ritmo de red.

local Run = {}

Run.carHalfWidth = 2.8
Run.carHalfLength = 5
-- Frecuencias de red (veces por segundo).
Run.reportRate = 20
Run.stateRate = 8

-- La velocidad de crucero sube de esta fracción del tope hasta el tope.
-- Multiplica la velocidad de todos los autos: sube el ritmo sin tocar sus stats.
Run.speedScale = 1.45
Run.cruiseStart = 0.75
Run.cruiseRampDistance = 5000

-- Plata por sobrevivir.
Run.cashPerSecond = 3
Run.cashPerSecondGrowth = 0.04

Run.nearMissCash = 15
-- Pasar a menos de esto de un obstáculo cuenta como "near miss".
Run.nearMissClearance = 3
Run.jumpCash = 30
Run.driftCashPerSecond = 12

-- Combo: cada hazaña suma 1; chocar lo corta.
Run.comboStep = 0.08
Run.comboMax = 4
Run.comboTimeout = 5

Run.invulnerableSeconds = 0.7
Run.crashSlowSeconds = 0.8

-- Ventaja sobre la policía: chocar o frenar la achica y a cero te atrapan.
Run.gapMax = 100
Run.gapRecoveryStart = 4
Run.gapRecoveryMin = 1.5
-- Cuánto baja la recuperación por segundo de run.
Run.gapRecoveryDecay = 0.025
-- Ventaja ganada o perdida por cada stud/s respecto de la velocidad de crucero.
Run.gapPerSpeed = 0.14
-- El helicóptero te marca y cuesta más sacar ventaja.
Run.helicopterSeconds = 45
Run.helicopterRecoveryFactor = 0.75

-- Un patrullero nuevo por segundo (la gracia del juego).
Run.copInterval = 1
Run.initialCops = 6

-- Gracia inicial para que nadie pierda en los primeros segundos.
Run.graceSeconds = 3
-- Cuánto espera el server una respuesta a la oferta de Continue.
Run.continueWindowSeconds = 9
Run.reviveInvulnerableSeconds = 3

-- Anti exploit del reporte de posición.
Run.speedTolerance = 1.3
Run.distanceSlack = 20
Run.maxStrikes = 25

return Run
