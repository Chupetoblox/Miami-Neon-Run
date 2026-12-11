--!strict
-- Decide qué suena: música según dónde está el jugador y efectos según lo que pasa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.config.Audio)
local Cosmetics = require(Shared.config.Cosmetics)
local Payloads = require(Shared.net.Payloads)
local Sounds = require(script.Parent.Parent.view.Sounds)
local Widgets = require(script.Parent.Parent.ui.Widgets)
local InputController = require(script.Parent.InputController)
local PoliceController = require(script.Parent.PoliceController)
local ProfileController = require(script.Parent.ProfileController)
local RunController = require(script.Parent.RunController)

-- A esta distancia la sirena ya no se escucha.
local SIREN_RANGE = 220

local AudioController = {}

AudioController.name = "AudioController"

local siren: AudioPlayer
local upgrades: number? = nil

local function buildSiren()
	siren = Instance.new("AudioPlayer")
	siren.Asset = `rbxassetid://{Audio.siren.assetId}`
	siren.Looping = true
	siren.PlaybackSpeed = Audio.siren.speed
	siren.Volume = 0
	siren.Parent = SoundService
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = siren
	local wire = Instance.new("Wire")
	wire.SourceInstance = siren
	wire.TargetInstance = output
	wire.Parent = siren
end

local function updateSiren()
	local driving = RunController.phase() == "driving" or RunController.phase() == "down"
	local closeness = math.clamp(1 - PoliceController.nearest / SIREN_RANGE, 0, 1)
	siren.Volume = if driving then Audio.siren.volume * closeness else 0
	if driving and not siren.IsPlaying then
		siren:Play()
	elseif not driving and siren.IsPlaying then
		siren:Stop()
	end
end

local function honk()
	if RunController.phase() ~= "driving" then
		return
	end
	local profile = ProfileController.get()
	local id = profile and profile.data.equipped.horn
	local horn = id and Cosmetics.get(id)
	local pitch = if horn and horn.pitch then horn.pitch else 1
	Sounds.play(Audio.horn)
	-- La bocina comprada solo cambia el tono.
	for _, player in SoundService:GetChildren() do
		if player:IsA("AudioPlayer") and player.Asset == `rbxassetid://{Audio.horn.assetId}` then
			player.PlaybackSpeed = pitch
		end
	end
end

-- Suena cuando el server confirma una compra.
local function onProfile(profile: Payloads.Profile)
	local total = 0
	for _, car in profile.data.cars do
		total += 1
		for _, level in car.upgrades do
			total += level
		end
	end
	if upgrades and total > upgrades then
		Sounds.play(Audio.upgrade)
	end
	upgrades = total
end

function AudioController.init()
	buildSiren()
	Widgets.onClick = function()
		Sounds.play(Audio.click)
	end
	RunController.phaseChanged.connect(function(phase)
		Sounds.duck(phase == "down")
		if phase == "down" then
			Sounds.play(Audio.finalCrash)
		end
		Sounds.music(if phase == "hub" then Audio.hubMusic else Audio.runMusic)
	end)
	RunController.happened.connect(function(event)
		if event.kind == "crash" or event.kind == "spike" then
			Sounds.play(Audio.crash)
		elseif event.kind == "cash" then
			Sounds.play(Audio.cash)
		elseif event.kind == "power" then
			Sounds.play(Audio.upgrade)
		elseif event.kind == "nearMiss" then
			Sounds.play(Audio.nearMiss)
		end
	end)
	RunController.jumped.connect(function()
		Sounds.play(Audio.jump)
	end)
	RunController.boosted.connect(function()
		Sounds.play(Audio.nitro)
	end)
	RunController.ended.connect(function(summary)
		if summary.newRecord then
			Sounds.play(Audio.record)
		end
	end)
	InputController.honked.connect(honk)
	ProfileController.changed.connect(onProfile)
end

function AudioController.start()
	Sounds.preload({ Audio.crash, Audio.cash, Audio.nearMiss, Audio.nitro, Audio.horn, Audio.click })
	Sounds.music(Audio.hubMusic)
	RunService.Heartbeat:Connect(updateSiren)
end

return AudioController
