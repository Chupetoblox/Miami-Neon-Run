--!strict
-- Llamas del nitro y humo del derrape, pegados al auto del jugador.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarMotion = require(Shared.logic.CarMotion)

export type Effects = { update: (state: CarMotion.State) -> () }

local CarEffects = {}

local function emitter(
	root: BasePart,
	position: Vector3,
	configure: (ParticleEmitter) -> ()
): ParticleEmitter
	local attachment = Instance.new("Attachment")
	attachment.Position = position
	attachment.Parent = root
	local particles = Instance.new("ParticleEmitter")
	particles.Enabled = false
	particles.EmissionDirection = Enum.NormalId.Back
	configure(particles)
	particles.Parent = attachment
	return particles
end

local function flame(particles: ParticleEmitter)
	particles.Color = ColorSequence.new(Color3.fromRGB(120, 240, 255), Color3.fromRGB(255, 60, 200))
	particles.LightEmission = 1
	particles.Size = NumberSequence.new(1.5, 0)
	particles.Lifetime = NumberRange.new(0.12, 0.22)
	particles.Speed = NumberRange.new(24, 34)
	particles.Rate = 90
	particles.LockedToPart = true
end

local function smoke(particles: ParticleEmitter)
	particles.Color = ColorSequence.new(Color3.fromRGB(225, 190, 255))
	particles.Size = NumberSequence.new(1.2, 4.5)
	particles.Transparency = NumberSequence.new(0.4, 1)
	particles.Lifetime = NumberRange.new(0.4, 0.75)
	particles.Speed = NumberRange.new(2, 6)
	particles.Rate = 38
	particles.SpreadAngle = Vector2.new(30, 30)
end

function CarEffects.attach(car: Model): Effects
	local root = car.PrimaryPart :: BasePart
	local flames = {
		emitter(root, Vector3.new(-1.4, 1.5, 5.8), flame),
		emitter(root, Vector3.new(1.4, 1.5, 5.8), flame),
	}
	local smokes = {
		emitter(root, Vector3.new(-2.8, 0.6, 3.8), smoke),
		emitter(root, Vector3.new(2.8, 0.6, 3.8), smoke),
	}
	return {
		update = function(state: CarMotion.State)
			for _, particles in flames do
				particles.Enabled = state.boosting
			end
			for _, particles in smokes do
				particles.Enabled = state.drifting or state.slowed > 0
			end
		end,
	}
end

return CarEffects
