--!strict
--[[
	Manejo con el Input Action System: teclado, mando y botones táctiles apuntan a las
	mismas acciones. En el celular el auto acelera solo.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarMotion = require(Shared.logic.CarMotion)
local Signal = require(Shared.util.Signal)

local InputController = {}

InputController.name = "InputController"
InputController.honked = Signal.new() :: Signal.Signal<boolean>

local context: InputContext
local actions: { [string]: InputAction } = {}

local BINDINGS: { [string]: { Enum.KeyCode } } = {
	Gas = { Enum.KeyCode.W, Enum.KeyCode.Up, Enum.KeyCode.ButtonR2 },
	Brake = { Enum.KeyCode.S, Enum.KeyCode.Down, Enum.KeyCode.ButtonL2 },
	Left = { Enum.KeyCode.A, Enum.KeyCode.Left, Enum.KeyCode.DPadLeft },
	Right = { Enum.KeyCode.D, Enum.KeyCode.Right, Enum.KeyCode.DPadRight },
	Drift = { Enum.KeyCode.Space, Enum.KeyCode.ButtonX },
	Nitro = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonA },
	Horn = { Enum.KeyCode.H, Enum.KeyCode.ButtonY },
}

local function addBinding(action: InputAction, key: Enum.KeyCode)
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = action
end

local function create()
	context = Instance.new("InputContext")
	context.Name = "Driving"
	context.Priority = 3000
	context.Sink = true
	context.Enabled = false
	for name, keys in BINDINGS do
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		for _, key in keys do
			addBinding(action, key)
		end
		action.Parent = context
		actions[name] = action
	end
	-- El stick izquierdo dobla de forma analógica.
	local stick = Instance.new("InputAction")
	stick.Name = "Stick"
	stick.Type = Enum.InputActionType.Direction2D
	addBinding(stick, Enum.KeyCode.Thumbstick1)
	stick.Parent = context
	actions.Stick = stick
	context.Parent = ReplicatedStorage
end

-- Conecta un botón táctil a una acción.
function InputController.bindButton(actionName: string, button: GuiButton)
	local binding = Instance.new("InputBinding")
	binding.Name = "Touch"
	binding.UIButton = button
	binding.Parent = actions[actionName]
end

function InputController.setDriving(driving: boolean)
	context.Enabled = driving
end

function InputController.usingTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function pressed(name: string): boolean
	return actions[name]:GetState() == true
end

function InputController.read(): CarMotion.Input
	local stick = actions.Stick:GetState() :: Vector2
	local steer = (if pressed("Right") then 1 else 0) - (if pressed("Left") then 1 else 0)
	if math.abs(stick.X) > 0.15 then
		steer = stick.X
	end
	local brake = pressed("Brake") or stick.Y < -0.7
	local automatic = InputController.usingTouch() and not brake
	return {
		throttle = if pressed("Gas") or automatic then 1 else 0,
		steer = steer,
		brake = brake,
		drift = pressed("Drift"),
		nitro = pressed("Nitro"),
	}
end

function InputController.init()
	create()
	actions.Horn.Pressed:Connect(function()
		InputController.honked.fire(true)
	end)
end

return InputController
