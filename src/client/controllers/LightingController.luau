--!strict
-- Luz de cada escenario: atardecer en el garage, un tono por zona y los eventos.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.art.Parts)
local Zones = require(Shared.config.Zones)
local EventController = require(script.Parent.EventController)
local ProfileController = require(script.Parent.ProfileController)
local RunController = require(script.Parent.RunController)

type Preset = {
	clock: number,
	ambient: Color3,
	outdoor: Color3,
	brightness: number,
	haze: Color3,
	decay: Color3,
	density: number,
	tint: Color3,
}

local rgb = Color3.fromRGB

local PRESETS: { [string]: Preset } = {
	hub = {
		clock = 18.15,
		ambient = rgb(130, 80, 165),
		outdoor = rgb(180, 105, 175),
		brightness = 1.8,
		haze = rgb(255, 105, 175),
		decay = rgb(105, 45, 160),
		density = 0.32,
		tint = rgb(255, 232, 250),
	},
	beach = {
		clock = 17.9,
		ambient = rgb(118, 82, 145),
		outdoor = rgb(165, 110, 168),
		brightness = 1.4,
		haze = rgb(255, 112, 158),
		decay = rgb(110, 40, 150),
		density = 0.36,
		tint = rgb(255, 234, 246),
	},
	downtown = {
		clock = 19.2,
		ambient = rgb(90, 60, 150),
		outdoor = rgb(100, 80, 170),
		brightness = 1.2,
		haze = rgb(150, 80, 220),
		decay = rgb(50, 30, 110),
		density = 0.3,
		tint = rgb(238, 232, 255),
	},
	swamp = {
		clock = 18.4,
		ambient = rgb(60, 110, 110),
		outdoor = rgb(90, 150, 130),
		brightness = 1.3,
		haze = rgb(90, 200, 160),
		decay = rgb(30, 80, 90),
		density = 0.36,
		tint = rgb(232, 255, 244),
	},
	skyway = {
		clock = 18.9,
		ambient = rgb(80, 80, 160),
		outdoor = rgb(120, 110, 190),
		brightness = 1.4,
		haze = rgb(110, 140, 255),
		decay = rgb(60, 40, 130),
		density = 0.24,
		tint = rgb(236, 240, 255),
	},
	port = {
		clock = 18.1,
		ambient = rgb(110, 80, 120),
		outdoor = rgb(180, 120, 120),
		brightness = 1.6,
		haze = rgb(255, 140, 100),
		decay = rgb(90, 50, 110),
		density = 0.3,
		tint = rgb(255, 238, 232),
	},
	storm = {
		clock = 17.2,
		ambient = rgb(60, 70, 110),
		outdoor = rgb(80, 95, 135),
		brightness = 0.8,
		haze = rgb(90, 105, 150),
		decay = rgb(40, 45, 80),
		density = 0.44,
		tint = rgb(210, 225, 255),
	},
	neonNight = {
		clock = 0,
		ambient = rgb(110, 60, 180),
		outdoor = rgb(90, 60, 160),
		brightness = 0.7,
		haze = rgb(170, 60, 230),
		decay = rgb(30, 15, 70),
		density = 0.28,
		tint = rgb(255, 228, 255),
	},
}

local LightingController = {}

LightingController.name = "LightingController"

local atmosphere: Atmosphere
local bloom: BloomEffect
local correction: ColorCorrectionEffect
local rain: Part
local rainEmitter: ParticleEmitter
local runZone = Zones.starterId

local function effect(className: string): any
	local instance = Lighting:FindFirstChildOfClass(className) or Instance.new(className :: any)
	instance.Parent = Lighting
	return instance
end

local function apply()
	local event = EventController.get().id
	local inRun = RunController.phase() ~= "hub"
	local preset = PRESETS[if inRun then runZone else "hub"]
	if event ~= "clear" and inRun then
		preset = PRESETS[event]
	end
	Lighting.ClockTime = preset.clock
	Lighting.Ambient = preset.ambient
	Lighting.OutdoorAmbient = preset.outdoor
	Lighting.Brightness = preset.brightness
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 1
	atmosphere.Density = preset.density
	atmosphere.Color = preset.haze
	atmosphere.Decay = preset.decay
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.6
	correction.TintColor = preset.tint
	correction.Saturation = 0.24
	correction.Contrast = 0.12
	bloom.Intensity = if event == "neonNight" and inRun then 0.7 else 0.4
	bloom.Size = 20
	bloom.Threshold = 1.7
	rainEmitter.Enabled = event == "storm" and inRun
end

local function buildRain()
	rain = Parts.block(Workspace, {
		size = Vector3.new(110, 1, 110),
		cframe = CFrame.new(),
		color = Color3.new(1, 1, 1),
		transparency = 1,
		name = "Rain",
	})
	rainEmitter = Instance.new("ParticleEmitter")
	rainEmitter.Enabled = false
	rainEmitter.EmissionDirection = Enum.NormalId.Bottom
	rainEmitter.Color = ColorSequence.new(rgb(180, 205, 255))
	rainEmitter.Size = NumberSequence.new(0.25)
	rainEmitter.Squash = NumberSequence.new(3)
	rainEmitter.Transparency = NumberSequence.new(0.35)
	rainEmitter.Lifetime = NumberRange.new(0.6)
	rainEmitter.Speed = NumberRange.new(85)
	rainEmitter.Rate = 450
	rainEmitter.Parent = rain
end

function LightingController.init()
	atmosphere = effect("Atmosphere")
	bloom = effect("BloomEffect")
	-- Sin luna ni sol de Roblox: el sol lo dibuja view/Horizon.
	local sky = effect("Sky")
	sky.CelestialBodiesShown = false
	sky.StarCount = 1500
	correction = effect("ColorCorrectionEffect")
	buildRain()
	RunController.phaseChanged.connect(function(phase)
		if phase == "loading" then
			local profile = ProfileController.get()
			runZone = if profile then profile.data.selectedZone else Zones.starterId
		end
		apply()
	end)
	EventController.changed.connect(apply)
end

function LightingController.start()
	apply()
	RunService.Heartbeat:Connect(function()
		local camera = Workspace.CurrentCamera
		if rainEmitter.Enabled and camera then
			rain.Position = camera.CFrame.Position
				+ camera.CFrame.LookVector * 30
				+ Vector3.new(0, 30, 0)
		end
	end)
end

return LightingController
