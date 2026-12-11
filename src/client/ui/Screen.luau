--!strict
--[[
	Capas de la interfaz. Se diseña sobre 1280x720 y se escala a la pantalla, así
	entra igual en un celular que en un monitor.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Screen = {}

local REFERENCE = Vector2.new(1280, 720)

function Screen.layer(name: string, order: number): Frame
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = order
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 10 then
			local camera = Workspace.CurrentCamera
			size = if camera then camera.ViewportSize else REFERENCE
		end
		local factor = math.clamp(math.min(size.X / REFERENCE.X, size.Y / REFERENCE.Y), 0.45, 1.6)
		scale.Scale = factor
		root.Size = UDim2.fromOffset(size.X / factor, size.Y / factor)
	end

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fit()
	return root
end

return Screen
