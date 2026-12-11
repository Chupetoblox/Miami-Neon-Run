--!strict
-- Una ventana a la vez, con pestañas opcionales. Se vuelve a dibujar cuando cambian los datos.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.util.Signal)
local Screen = require(script.Parent.Screen)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

export type Tab = {
	name: string,
	render: (list: ScrollingFrame) -> (),
}

export type Page = { title: string, tabs: { Tab } }

local Modal = {}

Modal.openChanged = Signal.new() :: Signal.Signal<boolean>

local root: Frame? = nil
local page: Page? = nil
local selected = 1
local window: Frame? = nil

local function layer(): Frame
	local current = root or Screen.layer("Menus", 5)
	root = current
	return current
end

local function draw()
	local current = page
	if not current then
		return
	end
	local previous = window and window:FindFirstChild("List") :: ScrollingFrame?
	local scrolled = if previous then previous.CanvasPosition else Vector2.zero
	if window then
		window:Destroy()
	end
	local panel = Widgets.panel(layer(), {
		size = UDim2.fromOffset(860, 580),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})
	panel.Active = true
	window = panel
	Widgets.text(
		panel,
		{ size = UDim2.new(1, -120, 0, 44), position = UDim2.fromOffset(28, 14) },
		current.title,
		30,
		{
			font = Theme.title,
			align = Enum.TextXAlignment.Left,
			color = Theme.cyan,
		}
	)
	local close = Widgets.button(panel, {
		size = UDim2.fromOffset(56, 48),
		position = UDim2.new(1, -16, 0, 14),
		anchor = Vector2.new(1, 0),
	}, "X", Theme.red, 24, Modal.close)
	local top = 72
	if #current.tabs > 1 then
		local width = math.floor(804 / #current.tabs) - 8
		for index, tab in current.tabs do
			Widgets.button(
				panel,
				{
					size = UDim2.fromOffset(width, 44),
					position = UDim2.fromOffset(28 + (index - 1) * (width + 8), top),
				},
				tab.name,
				if index == selected then Theme.pink else Theme.violet,
				18,
				function()
					selected = index
					if window then
						window:Destroy()
						window = nil
					end
					draw()
				end
			)
		end
		top += 56
	end
	local list = Widgets.list(panel, {
		size = UDim2.new(1, -48, 1, -top - 20),
		position = UDim2.fromOffset(24, top),
		name = "List",
	}, 10)
	current.tabs[selected].render(list)
	list.CanvasPosition = scrolled
	if
		GuiService.SelectedObject == nil
		and game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Gamepad
	then
		GuiService.SelectedObject = close
	end
end

function Modal.open(content: Page, tab: number?)
	if window then
		window:Destroy()
		window = nil
	end
	page = content
	selected = tab or 1
	draw()
	if window then
		Widgets.pop(window, 0.85)
	end
	Modal.openChanged.fire(true)
end

function Modal.close()
	page = nil
	GuiService.SelectedObject = nil
	if window then
		window:Destroy()
		window = nil
		Modal.openChanged.fire(false)
	end
end

function Modal.refresh()
	draw()
end

return Modal
