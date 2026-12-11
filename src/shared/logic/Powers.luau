--!strict
-- Powerups activos: cuánto le queda a cada uno y qué permiten.

local Config = require("../config/PowerUps")

-- Segundos que quedan de cada powerup (0 o ausente: apagado).
export type Active = { [string]: number }

local Powers = {}

function Powers.isPower(kind: string): boolean
	return Config.list[kind] ~= nil
end

function Powers.grant(active: Active, kind: string)
	active[kind] = Config.list[kind].seconds
end

function Powers.tick(active: Active, dt: number)
	for kind, left in active do
		active[kind] = math.max(0, left - dt)
	end
end

function Powers.has(active: Active, kind: string): boolean
	return (active[kind] or 0) > 0
end

-- Con turbo o fantasma los obstáculos no te tocan.
function Powers.immune(active: Active): boolean
	return Powers.has(active, "turbo") or Powers.has(active, "ghost")
end

function Powers.magnet(active: Active, base: number): number
	return if Powers.has(active, "magnet") then math.max(base, Config.magnetRadius) else base
end

return Powers
