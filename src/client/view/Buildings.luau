--!strict
--[[
	Edificios a los costados de la avenida, estilo art deco costero. Cada uno mira a
	la calle: ventanas encendidas por piso, columnas, remate escalonado y neón.
	"base" está en el suelo, en el frente del edificio; +X local apunta a la calle.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.art.Parts)
local Props = require(Shared.art.Props)
local Rng = require(Shared.logic.Rng)

local Buildings = {}

local rgb = Color3.fromRGB

local PASTELS = {
	rgb(255, 138, 170),
	rgb(104, 208, 208),
	rgb(255, 186, 132),
	rgb(166, 128, 236),
	rgb(244, 220, 240),
	rgb(120, 160, 244),
}

local NIGHT = {
	rgb(46, 30, 90),
	rgb(30, 38, 92),
	rgb(70, 30, 92),
	rgb(24, 24, 56),
}

local WARM = rgb(255, 214, 140)
local COOL = rgb(150, 232, 255)
local DARK = rgb(28, 18, 48)

export type Style = {
	accent: Color3,
	secondary: Color3,
}

local function box(parent: Instance, size: Vector3, at: CFrame, color: Color3): Part
	return Parts.block(parent, { size = size, cframe = at, color = color })
end

-- Una franja de ventanas por piso, cortada por columnas para que parezca vidriera.
local function windows(
	parent: Instance,
	base: CFrame,
	width: number,
	height: number,
	wall: Color3,
	rng: Rng.Rng
)
	local floors = math.clamp(math.floor((height - 9) / 7), 1, 9)
	local spacing = (height - 9) / floors
	for floor = 1, floors do
		local y = 9 + (floor - 0.5) * spacing
		local lit = rng.number()
		Parts.block(parent, {
			size = Vector3.new(0.3, 3, width - 4),
			cframe = base * CFrame.new(0.15, y, 0),
			color = if lit < 0.45 then WARM elseif lit < 0.75 then COOL else DARK,
			material = if lit < 0.75 then Enum.Material.Neon else Enum.Material.Glass,
			transparency = if lit < 0.75 then 0.25 else 0,
		})
	end
	local columns = math.max(2, math.floor(width / 7))
	for column = 1, columns - 1 do
		local z = -width / 2 + column * width / columns
		box(
			parent,
			Vector3.new(0.7, height - 9, 1.2),
			base * CFrame.new(0.3, (height + 9) / 2, z),
			wall
		)
	end
end

-- Planta baja: vidriera iluminada y toldo de color.
local function storefront(parent: Instance, base: CFrame, width: number, style: Style, rng: Rng.Rng)
	local awning = if rng.number() < 0.5 then style.accent else style.secondary
	Parts.block(parent, {
		size = Vector3.new(0.3, 5, width - 5),
		cframe = base * CFrame.new(0.15, 3.2, 0),
		color = if rng.number() < 0.5 then COOL else WARM,
		material = Enum.Material.Neon,
		transparency = 0.45,
	})
	for z = -width / 2 + 5, width / 2 - 5, 7 do
		box(parent, Vector3.new(0.5, 5.4, 0.5), base * CFrame.new(0.4, 2.9, z), DARK)
	end
	box(parent, Vector3.new(3.2, 0.5, width - 3), base * CFrame.new(1.4, 6.6, 0), awning)
	Parts.neon(parent, Vector3.new(0.3, 0.3, width - 3), base * CFrame.new(3, 6.4, 0), awning)
end

-- Cartel vertical que sale de la fachada y se lee viniendo por la calle.
local function bladeSign(
	parent: Instance,
	base: CFrame,
	height: number,
	z: number,
	style: Style,
	rng: Rng.Rng
)
	local color = if rng.number() < 0.5 then style.accent else style.secondary
	local text = Props.signNames[rng.int(1, #Props.signNames)]
	local y = math.min(height - 4, 15)
	Parts.sign(parent, Vector3.new(11, 3.6, 0.6), base * CFrame.new(6.4, y, z), text, color)
	box(parent, Vector3.new(1.2, 0.3, 0.3), base * CFrame.new(0.6, y, z), DARK)
end

local function crown(
	parent: Instance,
	base: CFrame,
	depth: number,
	width: number,
	height: number,
	wall: Color3,
	trim: Color3,
	rng: Rng.Rng
)
	local center = base * CFrame.new(-depth / 2, height, 0)
	Parts.neon(parent, Vector3.new(depth + 1, 0.6, width + 1), center * CFrame.new(0, 0.1, 0), trim)
	local style = rng.int(1, 3)
	if style == 1 then
		box(parent, Vector3.new(depth * 0.7, 4, width * 0.6), center * CFrame.new(0, 2.3, 0), wall)
		box(parent, Vector3.new(depth * 0.45, 4, width * 0.3), center * CFrame.new(0, 6.3, 0), wall)
		Parts.neon(parent, Vector3.new(0.5, 9, 0.5), center * CFrame.new(0, 12.5, 0), trim)
	elseif style == 2 then
		-- Aleta central sobre la fachada.
		box(parent, Vector3.new(1.4, 12, 3), base * CFrame.new(0.2, height + 2, 0), wall)
		Parts.neon(parent, Vector3.new(0.4, 17, 0.5), base * CFrame.new(1, height - 1, 0), trim)
	end
end

function Buildings.deco(
	parent: Instance,
	base: CFrame,
	width: number,
	height: number,
	night: boolean,
	style: Style,
	rng: Rng.Rng
)
	local palette = if night then NIGHT else PASTELS
	local wall = palette[rng.int(1, #palette)]
	local trim = if rng.number() < 0.5 then style.accent else style.secondary
	local depth = 24
	box(
		parent,
		Vector3.new(depth, height, width),
		base * CFrame.new(-depth / 2, height / 2, 0),
		wall
	)
	windows(parent, base, width, height, wall, rng)
	storefront(parent, base, width, style, rng)
	-- Esquinas con neón: recortan la silueta contra el cielo.
	for _, side in { -1, 1 } do
		Parts.neon(
			parent,
			Vector3.new(0.35, height - 7, 0.35),
			base * CFrame.new(0.35, (height + 7) / 2, side * (width / 2 - 0.2)),
			trim
		)
	end
	crown(parent, base, depth, width, height, wall, trim, rng)
	if rng.number() < 0.4 then
		bladeSign(parent, base, height, rng.range(-width / 4, width / 4), style, rng)
	end
end

return Buildings
