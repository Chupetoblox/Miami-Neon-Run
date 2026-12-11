--!strict
-- Publica el perfil al cliente cada vez que cambia.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Signal = require(Shared.util.Signal)
local ServerNet = require(script.Parent.Parent.net.ServerNet)
local DataService = require(script.Parent.DataService)
local PassService = require(script.Parent.PassService)

local ProfileService = {}

ProfileService.name = "ProfileService"
ProfileService.changed = Signal.new() :: Signal.Signal<Player>

function ProfileService.send(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local payload: Payloads.Profile = {
		data = data,
		perks = PassService.perks(player),
		passes = PassService.owned(player),
		offlineCash = DataService.offlineCash(player),
		offersAllowed = PassService.offersAllowed(player),
	}
	ServerNet.send(Remotes.profile, player, payload)
end

-- Avisa al cliente y a los sistemas que muestran datos (garage, ranking).
function ProfileService.publish(player: Player)
	ProfileService.send(player)
	ProfileService.changed.fire(player)
end

local function onLoaded(player: Player)
	PassService.refresh(player)
	PassService.loadPolicy(player)
	ProfileService.publish(player)
end

function ProfileService.init()
	DataService.profileLoaded.connect(function(player)
		task.spawn(onLoaded, player)
	end)
	-- El cliente puede arrancar después de que se cargaron los datos.
	ServerNet.listen(Remotes.clientReady, Payloads.parseEmpty, ProfileService.send)
end

return ProfileService
