--!strict
-- El sol synthwave en el horizonte. Acompaña al auto para quedar siempre lejos.

local Workspace = game:GetService("Workspace")

local Horizon = {}

local DISTANCE = 950
local SIZE = 330
local STRIPS = 34

local TOP = Color3.fromRGB(255, 232, 120)
local BOTTOM = Color3.fromRGB(255, 40, 160)

local anchor: Part? = nil

-- El disco se dibuja con franjas; abajo se separan como en los afiches retro.
local function disc(parent: BillboardGui)
	for index = 1, STRIPS do
		local t = (index - 0.5) / STRIPS
		local offset = t * 2 - 1
		local chord = math.sqrt(1 - offset * offset)
		local gap = if t > 0.5 then (t - 0.5) * 1.25 else -0.08
		local strip = Instance.new("Frame")
		strip.BorderSizePixel = 0
		strip.AnchorPoint = Vector2.new(0.5, 0)
		strip.Position = UDim2.fromScale(0.5, (index - 1) / STRIPS)
		strip.Size = UDim2.fromScale(chord, (1 - gap) / STRIPS)
		strip.BackgroundColor3 = TOP:Lerp(BOTTOM, t)
		strip.Parent = parent
	end
end

local function build(): Part
	local part = Instance.new("Part")
	part.Name = "Sun"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(SIZE, SIZE)
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.MaxDistance = math.huge
	gui.Parent = part
	disc(gui)
	return part
end

function Horizon.show(focus: Vector3)
	local sun = anchor or build()
	anchor = sun
	sun.Position = Vector3.new(focus.X * 0.5, 95, focus.Z - DISTANCE)
	sun.Parent = Workspace
end

function Horizon.hide()
	if anchor then
		anchor.Parent = nil
	end
end

return Horizon
