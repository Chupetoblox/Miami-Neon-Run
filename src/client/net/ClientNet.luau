--!strict
-- Lado cliente de la red: solo pide y escucha.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.net.Remotes)

local ClientNet = {}

local function resolve(definition: Remotes.Definition): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(Remotes.folderName)
	return folder:WaitForChild(definition.name) :: RemoteEvent
end

function ClientNet.send(definition: Remotes.Definition, payload: unknown?)
	resolve(definition):FireServer(payload)
end

function ClientNet.listen<T>(definition: Remotes.Definition, handler: (payload: T) -> ())
	resolve(definition).OnClientEvent:Connect(handler)
end

return ClientNet
