--!strict
-- Único punto de entrada del server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bootstrap = require(Shared.util.Bootstrap)

local server = script.Parent

-- El orden es explícito: red, datos y después los sistemas que los usan.
local modules: { Bootstrap.Module } = {
	require(server.net.ServerNet) :: Bootstrap.Module,
	require(server.services.PassService) :: Bootstrap.Module,
	require(server.services.ProfileService) :: Bootstrap.Module,
	require(server.services.GarageService) :: Bootstrap.Module,
	require(server.services.LeaderboardService) :: Bootstrap.Module,
	require(server.services.EventService) :: Bootstrap.Module,
	require(server.services.MetaService) :: Bootstrap.Module,
	require(server.services.StoreService) :: Bootstrap.Module,
	require(server.services.ChaseService) :: Bootstrap.Module,
	require(server.services.DataService) :: Bootstrap.Module,
}

if Bootstrap.run(modules, warn) then
	print(`[Boot] server ready ({#modules} modules)`)
end
