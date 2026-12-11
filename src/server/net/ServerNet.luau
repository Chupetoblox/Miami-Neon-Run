--!strict
-- Lado server de la red: crea los remotes, limita la frecuencia y valida antes de entregar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RateLimiter = require(Shared.logic.RateLimiter)
local Remotes = require(Shared.net.Remotes)

local ServerNet = {}

ServerNet.name = "ServerNet"

local instances: { [string]: Instance } = {}
local limiters: { RateLimiter.RateLimiter } = {}

function ServerNet.init()
	local folder = Instance.new("Folder")
	folder.Name = Remotes.folderName
	for _, definition in Remotes.all do
		local remote = Instance.new(definition.className)
		remote.Name = definition.name
		remote.Parent = folder
		instances[definition.name] = remote
	end
	-- Se publica al final para que el cliente vea la carpeta ya completa.
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter.forget(player)
		end
	end)
end

--[[
	parse convierte los argumentos crudos en un payload válido o devuelve nil.
	Las peticiones inválidas o demasiado frecuentes se descartan en silencio.
]]
function ServerNet.listen<T>(
	definition: Remotes.Definition,
	parse: (...unknown) -> T?,
	handler: (player: Player, payload: T) -> ()
)
	local limit = assert(definition.limit, `remote {definition.name} has no rate limit`)
	local limiter = RateLimiter.new(limit, os.clock)
	table.insert(limiters, limiter)

	local remote = instances[definition.name] :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, ...: unknown)
		if not limiter.tryConsume(player) then
			return
		end
		local payload = parse(...)
		if payload ~= nil then
			handler(player, payload)
		end
	end)
end

function ServerNet.send(definition: Remotes.Definition, player: Player, payload: unknown)
	local remote = instances[definition.name] :: RemoteEvent
	remote:FireClient(player, payload)
end

function ServerNet.broadcast(definition: Remotes.Definition, payload: unknown)
	local remote = instances[definition.name] :: RemoteEvent
	remote:FireAllClients(payload)
end

return ServerNet
