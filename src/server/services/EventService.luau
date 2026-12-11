--!strict
-- Rota los eventos de la ciudad (tormenta, noche neón) para todo el server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Events = require(Shared.config.Events)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local ServerNet = require(script.Parent.Parent.net.ServerNet)
local DataService = require(script.Parent.DataService)

local EventService = {}

EventService.name = "EventService"

local index = 1
local endsAt = 0

function EventService.current(): Events.Event
	return Events.list[index]
end

local function payload(): Payloads.CityEvent
	local event = EventService.current()
	return {
		id = event.id,
		name = event.name,
		banner = event.banner,
		grip = event.gripMultiplier,
		seconds = math.max(0, endsAt - os.clock()),
	}
end

local function advance(to: number)
	index = (to - 1) % #Events.list + 1
	endsAt = os.clock() + EventService.current().seconds
	ServerNet.broadcast(Remotes.cityEvent, payload())
end

-- Solo para pruebas en Studio: salta a un evento puntual.
function EventService.force(eventId: string)
	for position, event in Events.list do
		if event.id == eventId then
			advance(position)
			return
		end
	end
end

function EventService.start()
	DataService.profileLoaded.connect(function(player: Player)
		if player.Parent == Players then
			ServerNet.send(Remotes.cityEvent, player, payload())
		end
	end)
	task.spawn(function()
		advance(1)
		while true do
			task.wait(1)
			if os.clock() >= endsAt then
				advance(index + 1)
			end
		end
	end)
end

return EventService
