--!strict
-- Alquiler del garage mientras el jugador no estaba.

local Cars = require("../config/Cars")
local Config = require("../config/Offline")
local RebirthConfig = require("../config/Rebirth")
local Economy = require("./Economy")
local ProfileSchema = require("./ProfileSchema")

local Offline = {}

function Offline.capHours(data: ProfileSchema.ProfileData): number
	local node = assert(RebirthConfig.node("rental"))
	return Config.capHours + (data.rebirthTree.rental or 0) * node.perLevel
end

function Offline.ratePerHour(data: ProfileSchema.ProfileData): number
	local total = 0
	for id in data.cars do
		local car = Cars.get(id)
		if car then
			total += car.rentPerHour
		end
	end
	return total * Economy.rebirthMultiplier(data)
end

function Offline.earnings(data: ProfileSchema.ProfileData, now: number): number
	if data.lastSeenAt <= 0 then
		return 0
	end
	local away = now - data.lastSeenAt
	if away < Config.minimumSeconds then
		return 0
	end
	local hours = math.min(away / 3600, Offline.capHours(data))
	return math.floor(hours * Offline.ratePerHour(data))
end

return Offline
