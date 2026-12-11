--!strict
-- Evento de la ciudad vigente (atardecer, tormenta o noche neón).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Signal = require(Shared.util.Signal)
local ClientNet = require(script.Parent.Parent.net.ClientNet)

local EventController = {}

EventController.name = "EventController"
EventController.changed = Signal.new() :: Signal.Signal<Payloads.CityEvent>

local current: Payloads.CityEvent =
	{ id = "clear", name = "Sunset", banner = "", grip = 1, seconds = 0 }

function EventController.get(): Payloads.CityEvent
	return current
end

function EventController.init()
	ClientNet.listen(Remotes.cityEvent, function(event: Payloads.CityEvent)
		current = event
		EventController.changed.fire(event)
	end)
end

return EventController
