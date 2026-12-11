--!strict
-- Pedidos al server que disparan los botones de los paneles.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.net.Remotes)
local ClientNet = require(script.Parent.Parent.Parent.net.ClientNet)

local Actions = {}

function Actions.send(remote: Remotes.Definition, payload: unknown?)
	ClientNet.send(remote, payload)
end

function Actions.buy(kind: "pass" | "product" | "cosmetic", key: string)
	ClientNet.send(Remotes.purchase, { kind = kind, key = key })
end

return Actions
