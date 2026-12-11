--!strict
-- Powerups que aparecen en la avenida. Solo se juntan jugando.

export type Kind = "turbo" | "ghost" | "magnet"

export type PowerUp = {
	name: string,
	-- Frase que aparece al agarrarlo.
	callout: string,
	seconds: number,
	color: { number },
}

local PowerUps = {}

-- Chance de que una fila traiga un powerup en el carril libre.
PowerUps.chance = 0.11

-- Orden fijo para que server y cliente sorteen igual.
PowerUps.order = { "turbo", "ghost", "magnet" }

PowerUps.list = {
	turbo = {
		name = "TURBO",
		callout = "TURBO! SMASH THROUGH",
		seconds = 4,
		color = { 255, 150, 30 },
	},
	ghost = { name = "GHOST", callout = "GHOST MODE!", seconds = 6, color = { 120, 240, 255 } },
	magnet = { name = "MAGNET", callout = "CASH MAGNET!", seconds = 9, color = { 80, 255, 130 } },
} :: { [string]: PowerUp }

PowerUps.turboSpeed = 1.4
-- Ventaja sobre la policía que se recupera por segundo con turbo.
PowerUps.turboGapPerSecond = 22
-- Alcance del imán mientras dura.
PowerUps.magnetRadius = 30

return PowerUps
