--!strict
-- Atajos para construir el mundo con partes.

export type Options = {
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	reflectance: number?,
	shape: Enum.PartType?,
	collide: boolean?,
	shadow: boolean?,
	name: string?,
}

local Parts = {}

function Parts.rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function configure(part: BasePart, parent: Instance, options: Options)
	part.Name = options.name or "Part"
	part.Size = options.size
	part.CFrame = options.cframe
	part.Color = options.color
	part.Material = options.material or Enum.Material.SmoothPlastic
	part.Transparency = options.transparency or 0
	part.Reflectance = options.reflectance or 0
	part.Anchored = true
	part.CanCollide = options.collide == true
	part.CanQuery = options.collide == true
	part.CanTouch = false
	part.CastShadow = options.shadow == true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
end

function Parts.block(parent: Instance, options: Options): Part
	local part = Instance.new("Part")
	if options.shape then
		part.Shape = options.shape
	end
	configure(part, parent, options)
	return part
end

function Parts.wedge(parent: Instance, options: Options): WedgePart
	local part = Instance.new("WedgePart")
	configure(part, parent, options)
	return part
end

function Parts.neon(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	return Parts.block(
		parent,
		{ size = size, cframe = cframe, color = color, material = Enum.Material.Neon }
	)
end

-- Pega una parte a la raíz para mover todo el modelo moviendo solo la raíz.
function Parts.attach(root: BasePart, part: BasePart)
	part.Anchored = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

function Parts.light(parent: BasePart, color: Color3, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = parent
	return light
end

-- Cartel con texto que brilla, en la cara frontal de una parte oscura.
function Parts.sign(
	parent: Instance,
	size: Vector3,
	cframe: CFrame,
	text: string,
	color: Color3
): Part
	local board = Parts.block(parent, {
		size = size,
		cframe = cframe,
		color = Color3.fromRGB(16, 10, 30),
		name = "Sign",
	})
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = 3
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.Michroma
		label.Text = text
		label.TextColor3 = color
		label.TextScaled = true
		label.Parent = gui
	end
	Parts.neon(
		parent,
		Vector3.new(size.X + 1, 0.4, 0.4),
		cframe * CFrame.new(0, size.Y / 2 + 0.3, 0),
		color
	)
	Parts.neon(
		parent,
		Vector3.new(size.X + 1, 0.4, 0.4),
		cframe * CFrame.new(0, -size.Y / 2 - 0.3, 0),
		color
	)
	return board
end

return Parts
