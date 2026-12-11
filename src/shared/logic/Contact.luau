--!strict
--[[
	Qué toca el auto entre dos posiciones. Lo usan el cliente (para reaccionar al
	instante) y el server (que decide el daño y la plata).
]]

local RunConfig = require("../config/Run")
local TrackConfig = require("../config/Track")
local TrackLayout = require("./TrackLayout")

local Contact = {}

-- Un tramo recorrido: de "from" a "to" en distancia, a la altura lateral "x".
export type Sweep = { x: number, from: number, to: number }

local function overlapsLength(sweep: Sweep, d: number, halfLength: number): boolean
	local reach = halfLength + RunConfig.carHalfLength
	return d + reach >= sweep.from and d - reach <= sweep.to
end

function Contact.obstacles(layout: TrackLayout.Layout, sweep: Sweep): { TrackLayout.Obstacle }
	local found = {}
	TrackLayout.each(layout, sweep.from - 30, sweep.to + 30, function(chunk)
		for _, obstacle in chunk.obstacles do
			if
				overlapsLength(sweep, obstacle.d, obstacle.halfLength)
				and math.abs(sweep.x - obstacle.x) < obstacle.halfWidth + RunConfig.carHalfWidth
			then
				table.insert(found, obstacle)
			end
		end
	end)
	return found
end

function Contact.ramp(layout: TrackLayout.Layout, sweep: Sweep): boolean
	local found = false
	TrackLayout.each(layout, sweep.from - 30, sweep.to + 30, function(chunk)
		for _, ramp in chunk.ramps do
			if
				overlapsLength(sweep, ramp.d, TrackConfig.rampHalfLength)
				and math.abs(sweep.x - ramp.x) < TrackConfig.rampHalfWidth
			then
				found = true
			end
		end
	end)
	return found
end

-- Premios al alcance del imán.
function Contact.pickups(
	layout: TrackLayout.Layout,
	sweep: Sweep,
	magnet: number
): { TrackLayout.Pickup }
	local found = {}
	TrackLayout.each(layout, sweep.from - magnet, sweep.to + magnet, function(chunk)
		for _, pickup in chunk.pickups do
			if
				pickup.d >= sweep.from - magnet
				and pickup.d <= sweep.to + magnet
				and math.abs(sweep.x - pickup.x) <= magnet
			then
				table.insert(found, pickup)
			end
		end
	end)
	return found
end

-- Obstáculos que quedaron atrás en este tramo, con la luz lateral que hubo.
function Contact.passed(
	layout: TrackLayout.Layout,
	sweep: Sweep
): { { obstacle: TrackLayout.Obstacle, clearance: number } }
	local found = {}
	TrackLayout.each(layout, sweep.from - 40, sweep.to, function(chunk)
		for _, obstacle in chunk.obstacles do
			local behind = obstacle.d + obstacle.halfLength + RunConfig.carHalfLength
			if behind >= sweep.from and behind < sweep.to then
				local clearance = math.abs(sweep.x - obstacle.x)
					- obstacle.halfWidth
					- RunConfig.carHalfWidth
				table.insert(found, { obstacle = obstacle, clearance = clearance })
			end
		end
	end)
	return found
end

return Contact
