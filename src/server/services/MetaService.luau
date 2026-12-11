--!strict
-- Compras con plata del juego, rebirth y misiones. Toda la validación vive en la lógica pura.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Zones = require(Shared.config.Zones)
local Economy = require(Shared.logic.Economy)
local Missions = require(Shared.logic.Missions)
local ProfileSchema = require(Shared.logic.ProfileSchema)
local Rebirth = require(Shared.logic.Rebirth)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local ServerNet = require(script.Parent.Parent.net.ServerNet)
local DataService = require(script.Parent.DataService)
local PassService = require(script.Parent.PassService)
local ProfileService = require(script.Parent.ProfileService)

local MISSION_CHECK_SECONDS = 60

local MetaService = {}

MetaService.name = "MetaService"

-- Aplica una operación sobre los datos y publica solo si cambió algo.
local function apply(
	player: Player,
	operation: (data: ProfileSchema.ProfileData) -> boolean
): boolean
	local data = DataService.get(player)
	if not data or not operation(data) then
		return false
	end
	ProfileService.publish(player)
	return true
end

local function listenId(
	remote: Remotes.Definition,
	operation: (
		data: ProfileSchema.ProfileData,
		id: string,
		player: Player
	) -> boolean
)
	ServerNet.listen(remote, Payloads.parseId, function(player, id)
		apply(player, function(data)
			return operation(data, id, player)
		end)
	end)
end

local function buyZone(player: Player, zoneId: string)
	local bought = apply(player, function(data)
		return Economy.buyZone(data, zoneId)
	end)
	if bought and Zones.get(zoneId) and PassService.offersAllowed(player) then
		ServerNet.send(Remotes.offer, player, { kind = "zone", zoneId = zoneId })
	end
end

function MetaService.init()
	ServerNet.listen(Remotes.buyUpgrade, Payloads.parseUpgrade, function(player, request)
		apply(player, function(data)
			return Economy.buyUpgrade(data, request.carId, request.upgradeId)
		end)
	end)
	listenId(Remotes.buyCar, Economy.buyCar)
	listenId(Remotes.equipCar, Economy.equipCar)
	ServerNet.listen(Remotes.buyZone, Payloads.parseId, buyZone)
	listenId(Remotes.selectZone, Economy.selectZone)
	listenId(Remotes.buyCosmetic, Economy.buyCosmetic)
	listenId(Remotes.toggleCosmetic, function(data, id, player)
		return Economy.toggleCosmetic(data, id, PassService.perks(player))
	end)
	listenId(Remotes.buyNode, Rebirth.buyNode)
	listenId(Remotes.claimMission, Missions.claim)
	ServerNet.listen(Remotes.rebirth, Payloads.parseEmpty, function(player)
		if apply(player, Rebirth.perform) then
			ServerNet.send(Remotes.notice, player, { kind = "rebirth" })
		end
	end)
end

-- Cambia las misiones cuando empieza un día nuevo.
function MetaService.start()
	local Players = game:GetService("Players")
	task.spawn(function()
		while true do
			task.wait(MISSION_CHECK_SECONDS)
			for _, player in Players:GetPlayers() do
				apply(player, function(data)
					return Missions.refresh(data, player.UserId, os.time())
				end)
			end
		end
	end)
end

return MetaService
