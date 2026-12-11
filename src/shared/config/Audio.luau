--!strict
--[[
	Sonidos de las bibliotecas licenciadas que Roblox ofrece para experiencias:
	APM Music (música) y Pro Sound Effects (efectos).
]]

export type Cue = {
	assetId: number,
	volume: number,
	speed: number,
	-- Variación aleatoria de velocidad para que las repeticiones no suenen iguales.
	jitter: number?,
	-- Segundos mínimos entre dos reproducciones.
	gap: number?,
	-- Cuántas pueden superponerse.
	voices: number?,
}

local Audio = {}

-- Música en loop (APM): "Infinite Void" en el garage, "Chasing the Digi-Pirates" en la run.
Audio.hubMusic = { assetId = 1842960025, volume = 0.3, speed = 1 } :: Cue
Audio.runMusic = { assetId = 9038253780, volume = 0.35, speed = 1 } :: Cue
Audio.duckedMusic = 0.25
Audio.musicFadeSeconds = 0.8

-- Sirena en loop: el volumen sube cuando hay patrulleros cerca.
Audio.siren = { assetId = 9117810961, volume = 0.55, speed = 1.05 } :: Cue
Audio.crash = {
	assetId = 9116546593,
	volume = 0.5,
	speed = 1.35,
	jitter = 0.2,
	gap = 0.35,
	voices = 3,
} :: Cue
Audio.finalCrash = { assetId = 9116546593, volume = 1, speed = 0.75 } :: Cue
Audio.cash = {
	assetId = 9125635650,
	volume = 0.3,
	speed = 1.9,
	jitter = 0.08,
	gap = 0.08,
	voices = 3,
} :: Cue
Audio.nearMiss =
	{ assetId = 9114373678, volume = 0.9, speed = 1.4, jitter = 0.1, gap = 0.2, voices = 2 } :: Cue
Audio.nitro = { assetId = 9114374050, volume = 1.1, speed = 0.8, gap = 0.6 } :: Cue
Audio.jump = { assetId = 9114374966, volume = 0.8, speed = 0.9 } :: Cue
Audio.upgrade = { assetId = 9125635650, volume = 0.55, speed = 1.2 } :: Cue
Audio.record = { assetId = 9125635650, volume = 0.9, speed = 0.9 } :: Cue
Audio.click = { assetId = 9125635650, volume = 0.18, speed = 2.6, gap = 0.05 } :: Cue
Audio.horn = { assetId = 9114402205, volume = 0.7, speed = 1, gap = 0.7 } :: Cue

return Audio
