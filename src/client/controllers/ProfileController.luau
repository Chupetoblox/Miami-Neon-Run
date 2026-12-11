--!strict
-- Copia local del perfil (solo lectura) y evento cuando cambia.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Signal = require(Shared.util.Signal)
local ClientNet = require(script.Parent.Parent.net.ClientNet)

local ProfileController = {}

ProfileController.name = "ProfileController"
ProfileController.changed = Signal.new() :: Signal.Signal<Payloads.Profile>

local current: Payloads.Profile? = nil

function ProfileController.get(): Payloads.Profile?
	return current
end

function ProfileController.init()
	ClientNet.listen(Remotes.profile, function(profile: Payloads.Profile)
		current = profile
		ProfileController.changed.fire(profile)
	end)
end

function ProfileController.start()
	ClientNet.send(Remotes.clientReady)
end

return ProfileController
