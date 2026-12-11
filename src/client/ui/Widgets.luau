--!strict
-- Piezas básicas de la interfaz: paneles, textos, botones, barras y listas.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Widgets = {}

-- Se conecta una vez para que todos los botones hagan "click".
Widgets.onClick = function() end

export type Box = {
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
}

local function place(object: GuiObject, box: Box)
	object.Size = box.size
	object.Position = box.position or UDim2.new()
	object.AnchorPoint = box.anchor or Vector2.zero
	object.LayoutOrder = box.order or 0
	if box.name then
		object.Name = box.name
	end
end

function Widgets.corner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function Widgets.stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function Widgets.gradient(parent: Instance, from: Color3, to: Color3, rotation: number)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(from, to)
	gradient.Rotation = rotation
	gradient.Parent = parent
end

function Widgets.frame(parent: Instance, box: Box): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	place(frame, box)
	frame.Parent = parent
	return frame
end

-- Panel oscuro con borde de neón.
function Widgets.panel(parent: Instance, box: Box, accent: Color3?): Frame
	local frame = Widgets.frame(parent, box)
	frame.BackgroundTransparency = 0.08
	frame.BackgroundColor3 = Theme.panel
	Widgets.corner(frame, 18)
	local stroke = Widgets.stroke(frame, Color3.new(1, 1, 1), 3)
	Widgets.gradient(stroke, accent or Theme.pink, Theme.cyan, 35)
	return frame
end

export type TextStyle = {
	color: Color3?,
	font: Enum.Font?,
	align: Enum.TextXAlignment?,
	outline: boolean?,
	wrap: boolean?,
}

function Widgets.text(
	parent: Instance,
	box: Box,
	text: string,
	textSize: number,
	style: TextStyle?
): TextLabel
	local options: TextStyle = style or {}
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	place(label, box)
	label.Font = options.font or Theme.body
	label.Text = text
	label.TextSize = textSize
	label.TextColor3 = options.color or Theme.text
	label.TextXAlignment = options.align or Enum.TextXAlignment.Center
	label.TextWrapped = options.wrap == true
	if options.outline then
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.ink
		stroke.Thickness = math.max(2, textSize / 12)
		stroke.Parent = label
	end
	label.Parent = parent
	return label
end

function Widgets.pop(object: GuiObject, strength: number)
	local scale = object:FindFirstChild("Pop") :: UIScale?
	if not scale then
		local created = Instance.new("UIScale")
		created.Name = "Pop"
		created.Parent = object
		scale = created
	end
	local current = scale :: UIScale
	current.Scale = strength
	TweenService:Create(current, TweenInfo.new(0.28, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

function Widgets.button(
	parent: Instance,
	box: Box,
	text: string,
	color: Color3,
	textSize: number,
	onActivated: (() -> ())?
): TextButton
	local button = Instance.new("TextButton")
	place(button, box)
	button.AutoButtonColor = true
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Theme.number
	button.Text = text
	button.TextSize = textSize
	button.TextColor3 = Theme.text
	button.TextWrapped = true
	Widgets.corner(button, 14)
	-- El degradado también tiñe el texto, así que solo oscurece apenas hacia abajo.
	Widgets.gradient(button, Color3.new(1, 1, 1), Color3.fromRGB(185, 180, 200), 90)
	Widgets.stroke(button, color:Lerp(Color3.new(1, 1, 1), 0.45), 2)
	local outline = Instance.new("UIStroke")
	outline.Color = Theme.ink
	outline.Thickness = 1.4
	outline.Transparency = 0.2
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Parent = button
	button.Parent = parent
	if onActivated then
		button.Activated:Connect(function()
			Widgets.onClick()
			Widgets.pop(button, 0.92)
			onActivated()
		end)
	end
	return button
end

-- Barra de progreso; la función devuelta recibe un valor entre 0 y 1.
function Widgets.bar(parent: Instance, box: Box, color: Color3): (Frame, (number) -> ())
	local back = Widgets.frame(parent, box)
	back.BackgroundTransparency = 0.25
	back.BackgroundColor3 = Theme.ink
	Widgets.corner(back, 8)
	Widgets.stroke(back, color, 2)
	local fill = Widgets.frame(back, { size = UDim2.fromScale(1, 1) })
	fill.BackgroundTransparency = 0
	fill.BackgroundColor3 = color
	Widgets.corner(fill, 8)
	return back,
		function(value: number)
			local clamped = math.clamp(value, 0, 1)
			fill.Visible = clamped > 0.01
			fill.Size = UDim2.fromScale(clamped, 1)
		end
end

function Widgets.list(parent: Instance, box: Box, padding: number): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	place(scroll, box)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = Theme.cyan
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, padding)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, 4)
	inset.PaddingRight = UDim.new(0, 14)
	inset.PaddingTop = UDim.new(0, 4)
	inset.Parent = scroll
	scroll.Parent = parent
	return scroll
end

-- Fila de una lista con título, detalle y lugar para un botón a la derecha.
function Widgets.row(
	parent: Instance,
	order: number,
	title: string,
	detail: string,
	accent: Color3
): Frame
	local row = Widgets.frame(parent, { size = UDim2.new(1, 0, 0, 84), order = order })
	row.BackgroundTransparency = 0
	row.BackgroundColor3 = Theme.row
	Widgets.corner(row, 12)
	local stripe =
		Widgets.frame(row, { size = UDim2.new(0, 8, 1, -16), position = UDim2.fromOffset(8, 8) })
	stripe.BackgroundTransparency = 0
	stripe.BackgroundColor3 = accent
	Widgets.corner(stripe, 4)
	Widgets.text(
		row,
		{ size = UDim2.new(1, -230, 0, 28), position = UDim2.fromOffset(28, 12) },
		title,
		22,
		{
			align = Enum.TextXAlignment.Left,
			font = Theme.number,
		}
	)
	Widgets.text(
		row,
		{ size = UDim2.new(1, -230, 0, 34), position = UDim2.fromOffset(28, 42) },
		detail,
		16,
		{
			align = Enum.TextXAlignment.Left,
			color = Theme.muted,
			wrap = true,
		}
	)
	return row
end

-- Botón estándar del lado derecho de una fila.
function Widgets.rowButton(
	row: Frame,
	text: string,
	color: Color3,
	onActivated: (() -> ())?
): TextButton
	return Widgets.button(row, {
		size = UDim2.fromOffset(180, 56),
		position = UDim2.new(1, -14, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
	}, text, color, 20, onActivated)
end

return Widgets
