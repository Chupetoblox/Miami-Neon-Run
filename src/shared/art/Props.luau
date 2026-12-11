--!strict
-- Elementos del paisaje de Palm Shores: palmeras, faroles y carteles inventados.

local Parts = require("./Parts")

local Props = {}

Props.signNames = {
	"PALM SHORES",
	"FLAMINGO MOTEL",
	"SURF DINER",
	"COCO ARCADE",
	"SUNSET FM",
	"GATOR GRILL",
	"LAGOON CLUB",
	"NEON SODA CO.",
	"WAVE RENTALS",
	"MANGO BAY",
	"STARLITE PIER",
	"TIDE BANK",
}

local TRUNK = Color3.fromRGB(118, 72, 92)
local LEAF = Color3.fromRGB(34, 190, 150)

function Props.palm(
	parent: Instance,
	position: Vector3,
	height: number,
	turn: number,
	glow: Color3?
)
	local base = CFrame.new(position) * CFrame.Angles(0, turn, 0)
	local lean = 0
	local at = base
	local segment = height / 3
	for _ = 1, 3 do
		lean += 0.06
		at = at * CFrame.Angles(0, 0, lean * 0.7)
		Parts.block(parent, {
			size = Vector3.new(1.4, segment + 0.3, 1.4),
			cframe = at * CFrame.new(0, segment / 2, 0),
			color = TRUNK,
		})
		at = at * CFrame.new(0, segment, 0)
	end
	local crown = CFrame.new(at.Position)
	for leaf = 1, 6 do
		local spin = crown * CFrame.Angles(0, leaf * math.pi / 3 + turn, 0)
		Parts.block(parent, {
			size = Vector3.new(2.2, 0.35, 8),
			cframe = spin * CFrame.Angles(-0.35, 0, 0) * CFrame.new(0, 0, -3.8),
			color = LEAF,
		})
	end
	if glow then
		Parts.neon(parent, Vector3.new(1.7, 0.35, 1.7), base * CFrame.new(0, 2, 0), glow)
	end
end

function Props.lamp(parent: Instance, position: Vector3, color: Color3, lit: boolean)
	Parts.block(parent, {
		size = Vector3.new(0.6, 14, 0.6),
		cframe = CFrame.new(position + Vector3.new(0, 7, 0)),
		color = Color3.fromRGB(40, 34, 66),
	})
	local bulb = Parts.neon(
		parent,
		Vector3.new(3, 0.5, 1),
		CFrame.new(position + Vector3.new(0, 14, 0)),
		color
	)
	if lit then
		Parts.light(bulb, color, 38, 1.6)
	end
end

return Props
