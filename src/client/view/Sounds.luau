--!strict
-- Efectos y música sobre la API de audio: cada voz se crea una vez y se reutiliza.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.config.Audio)

type Channel = {
	voices: { AudioPlayer },
	nextVoice: number,
	playedAt: number,
}

local Sounds = {}

local channels: { [Audio.Cue]: Channel } = {}
local tracks: { [Audio.Cue]: AudioPlayer } = {}
local output: AudioDeviceOutput? = nil
local playing: Audio.Cue? = nil
local ducked = false
local random = Random.new()

local function device(): AudioDeviceOutput
	local current = output or Instance.new("AudioDeviceOutput")
	current.Parent = SoundService
	output = current
	return current
end

local function voice(cue: Audio.Cue): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = `rbxassetid://{cue.assetId}`
	player.Volume = cue.volume
	player.Parent = SoundService
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = device()
	wire.Parent = player
	return player
end

local function channel(cue: Audio.Cue): Channel
	local current = channels[cue]
	if not current then
		local voices = {}
		for _ = 1, cue.voices or 1 do
			table.insert(voices, voice(cue))
		end
		current = { voices = voices, nextVoice = 1, playedAt = 0 }
		channels[cue] = current
	end
	return current :: Channel
end

-- Deja las voces creadas para que el primer uso no llegue tarde.
function Sounds.preload(cues: { Audio.Cue })
	for _, cue in cues do
		channel(cue)
	end
end

function Sounds.play(cue: Audio.Cue)
	local current = channel(cue)
	if os.clock() - current.playedAt < (cue.gap or 0) then
		return
	end
	current.playedAt = os.clock()
	local player = current.voices[current.nextVoice]
	current.nextVoice = current.nextVoice % #current.voices + 1
	local jitter = cue.jitter or 0
	player.PlaybackSpeed = cue.speed * (1 + random:NextNumber(-jitter, jitter))
	player.TimePosition = 0
	player:Play()
end

local function fade(player: AudioPlayer, volume: number)
	local info = TweenInfo.new(Audio.musicFadeSeconds)
	TweenService:Create(player, info, { Volume = volume }):Play()
end

local function loopingTrack(cue: Audio.Cue): AudioPlayer
	local player = voice(cue)
	player.Looping = true
	player.Volume = 0
	tracks[cue] = player
	return player
end

local function applyVolumes()
	for cue, player in tracks do
		local target = if cue == playing
			then cue.volume * (if ducked then Audio.duckedMusic else 1)
			else 0
		fade(player, target)
	end
end

-- Cambia de tema con un fundido; el anterior se detiene al quedar mudo.
function Sounds.music(cue: Audio.Cue)
	if playing == cue then
		return
	end
	playing = cue
	local player = tracks[cue] or loopingTrack(cue)
	if not player.IsPlaying then
		player:Play()
	end
	applyVolumes()
	task.delay(Audio.musicFadeSeconds, function()
		for other, otherPlayer in tracks do
			if other ~= playing then
				otherPlayer:Stop()
			end
		end
	end)
end

function Sounds.duck(active: boolean)
	ducked = active
	applyVolumes()
end

return Sounds
