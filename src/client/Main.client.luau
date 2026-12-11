--!strict
-- Único punto de entrada del cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bootstrap = require(Shared.util.Bootstrap)

local client = script.Parent

local modules: { Bootstrap.Module } = {
	require(client.controllers.ProfileController) :: Bootstrap.Module,
	require(client.controllers.EventController) :: Bootstrap.Module,
	require(client.controllers.InputController) :: Bootstrap.Module,
	require(client.controllers.WorldController) :: Bootstrap.Module,
	require(client.controllers.PoliceController) :: Bootstrap.Module,
	require(client.controllers.RunController) :: Bootstrap.Module,
	require(client.controllers.CameraController) :: Bootstrap.Module,
	require(client.controllers.LightingController) :: Bootstrap.Module,
	require(client.controllers.HudController) :: Bootstrap.Module,
	require(client.controllers.MenuController) :: Bootstrap.Module,
	require(client.controllers.ShowroomController) :: Bootstrap.Module,
	require(client.controllers.ResultController) :: Bootstrap.Module,
	require(client.controllers.OfferController) :: Bootstrap.Module,
	require(client.controllers.AudioController) :: Bootstrap.Module,
}

if Bootstrap.run(modules, warn) then
	print(`[Boot] client ready ({#modules} modules)`)
end
