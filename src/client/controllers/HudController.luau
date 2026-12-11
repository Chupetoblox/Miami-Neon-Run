--!strict
-- Pantalla de la run: contador de patrulleros, plata, combo, vida, nitro y controles táctiles.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.util.Format)
local PowerUps = require(Shared.config.PowerUps)
local Payloads = require(Shared.net.Payloads)
local RunSim = require(Shared.logic.RunSim)
local Screen = require(script.Parent.Parent.ui.Screen)
local Theme = require(script.Parent.Parent.ui.Theme)
local Widgets = require(script.Parent.Parent.ui.Widgets)
local EventController = require(script.Parent.EventController)
local InputController = require(script.Parent.InputController)
local RunController = require(script.Parent.RunController)

local HudController = {}

HudController.name = "HudController"

local root: Frame
local touch: Frame
local cops: TextLabel
local plusOne: TextLabel
local clock: TextLabel
local cash: TextLabel
local combo: TextLabel
local busted: Frame
local setBusted: (number) -> ()
local setHealth: (number) -> ()
local setNitro: (number) -> ()
local popups: Frame
local banner: TextLabel
local flash: Frame
local active: TextLabel
local nitroLabel: TextLabel
local shownCops = 0
local popupOrder = 0

local function buildTop()
	cops = Widgets.text(root, {
		size = UDim2.fromOffset(520, 76),
		position = UDim2.new(0.5, 0, 0, 14),
		anchor = Vector2.new(0.5, 0),
	}, "COPS: 0", 64, { font = Theme.number, outline = true })
	plusOne = Widgets.text(root, {
		size = UDim2.fromOffset(220, 40),
		position = UDim2.new(0.5, 150, 0, 78),
		anchor = Vector2.new(0.5, 0),
	}, "+1 COP", 30, { font = Theme.number, color = Theme.pink, outline = true })
	plusOne.TextTransparency = 1
	clock = Widgets.text(root, {
		size = UDim2.fromOffset(200, 34),
		position = UDim2.new(0.5, 0, 0, 88),
		anchor = Vector2.new(0.5, 0),
	}, "0:00", 30, { font = Theme.number, color = Theme.cyan, outline = true })
	cash = Widgets.text(
		root,
		{
			size = UDim2.fromOffset(280, 46),
			position = UDim2.new(1, -24, 0, 66),
			anchor = Vector2.new(1, 0),
		},
		"$0",
		42,
		{
			font = Theme.number,
			color = Theme.green,
			align = Enum.TextXAlignment.Right,
			outline = true,
		}
	)
	combo = Widgets.text(
		root,
		{
			size = UDim2.fromOffset(280, 32),
			position = UDim2.new(1, -24, 0, 114),
			anchor = Vector2.new(1, 0),
		},
		"",
		26,
		{
			font = Theme.number,
			color = Theme.gold,
			align = Enum.TextXAlignment.Right,
			outline = true,
		}
	)
	banner = Widgets.text(root, {
		size = UDim2.fromOffset(700, 28),
		position = UDim2.new(0.5, 0, 0, 126),
		anchor = Vector2.new(0.5, 0),
	}, "", 18, { color = Theme.gold, outline = true })
end

local function buildBars()
	local box = Widgets.frame(root, {
		size = UDim2.fromOffset(360, 66),
		position = UDim2.new(0.5, 0, 1, -16),
		anchor = Vector2.new(0.5, 1),
	})
	local _, health = Widgets.bar(box, { size = UDim2.new(1, 0, 0, 24) }, Theme.pink)
	local _, nitro = Widgets.bar(
		box,
		{ size = UDim2.new(1, 0, 0, 18), position = UDim2.fromOffset(0, 34) },
		Theme.cyan
	)
	setHealth, setNitro = health, nitro
	Widgets.text(
		box,
		{ size = UDim2.new(1, 0, 0, 24) },
		"ARMOR",
		15,
		{ font = Theme.number, outline = true }
	)
	nitroLabel = Widgets.text(
		box,
		{ size = UDim2.new(1, 0, 0, 18), position = UDim2.fromOffset(0, 34) },
		"NITRO",
		13,
		{ font = Theme.number, outline = true }
	)
	local holder = Widgets.frame(root, {
		size = UDim2.fromOffset(420, 66),
		position = UDim2.fromScale(0.5, 0.3),
		anchor = Vector2.new(0.5, 0),
	})
	Widgets.text(
		holder,
		{ size = UDim2.new(1, 0, 0, 36) },
		"THEY'RE ON YOU!",
		30,
		{ font = Theme.number, color = Theme.red, outline = true }
	)
	local _, trapped = Widgets.bar(
		holder,
		{ size = UDim2.new(1, 0, 0, 20), position = UDim2.fromOffset(0, 42) },
		Theme.red
	)
	busted, setBusted = holder, trapped
	holder.Visible = false
end

local function buildActive()
	active = Widgets.text(root, {
		size = UDim2.fromOffset(640, 34),
		position = UDim2.new(0.5, 0, 1, -92),
		anchor = Vector2.new(0.5, 1),
	}, "", 26, { font = Theme.number, outline = true })
	active.RichText = true
end

-- "GHOST 4s   MAGNET 7s", cada uno con su color.
local function describePowers(powers: { [string]: number }): string
	local parts = {}
	for _, kind in PowerUps.order do
		local left = powers[kind] or 0
		if left > 0 then
			local info = PowerUps.list[kind]
			local color = info.color
			table.insert(
				parts,
				`<font color="rgb({color[1]},{color[2]},{color[3]})">{info.name} {math.ceil(left)}s</font>`
			)
		end
	end
	return table.concat(parts, "    ")
end

local function touchButton(
	action: string,
	text: string,
	box: Widgets.Box,
	color: Color3,
	textSize: number
)
	local button = Widgets.button(touch, box, text, color, textSize, nil)
	button.BackgroundTransparency = 0.25
	button.Selectable = false
	InputController.bindButton(action, button)
end

local function buildTouch()
	touch = Widgets.frame(root, { size = UDim2.fromScale(1, 1) })
	local function left(x: number): Widgets.Box
		return {
			size = UDim2.fromOffset(150, 150),
			position = UDim2.new(0, x, 1, -28),
			anchor = Vector2.new(0, 1),
		}
	end
	local function right(x: number, y: number, size: number): Widgets.Box
		return {
			size = UDim2.fromOffset(size, size),
			position = UDim2.new(1, -x, 1, -y),
			anchor = Vector2.new(1, 1),
		}
	end
	touchButton("Left", "◀", left(28), Theme.violet, 64)
	touchButton("Right", "▶", left(194), Theme.violet, 64)
	touchButton("Nitro", "NITRO", right(28, 28, 150), Theme.cyan, 30)
	touchButton("Drift", "DRIFT", right(194, 28, 130), Theme.pink, 28)
	touchButton("Brake", "BRAKE", right(44, 194, 110), Theme.red, 22)
	touchButton("Horn", "HORN", right(180, 180, 84), Theme.gold, 18)
end

local function popup(text: string, color: Color3)
	popupOrder += 1
	local label = Widgets.text(
		popups,
		{ size = UDim2.new(1, 0, 0, 34), order = -popupOrder },
		text,
		28,
		{ font = Theme.number, color = color, outline = true }
	)
	Widgets.pop(label, 1.5)
	task.delay(0.9, function()
		TweenService:Create(label, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		task.wait(0.3)
		label:Destroy()
	end)
	local children = popups:GetChildren()
	if #children > 6 then
		for _, child in children do
			if child:IsA("TextLabel") and child.LayoutOrder > -popupOrder + 4 then
				child:Destroy()
			end
		end
	end
end

local LABELS: { [string]: string } = { cash = "", bag = "MONEY BAG ", case = "BRIEFCASE!! " }

local function onEvent(event: RunSim.Event)
	if event.kind == "cash" then
		local label = event.label or ""
		popup(
			`{LABELS[label] or (label .. " ")}+{Format.cash(event.amount or 0)}`,
			if label == "case" then Theme.gold else Theme.green
		)
	elseif event.kind == "power" then
		local info = PowerUps.list[event.label or ""]
		if info then
			popup(info.callout, Color3.fromRGB(info.color[1], info.color[2], info.color[3]))
		end
	elseif event.kind == "crash" or event.kind == "spike" then
		flash.BackgroundTransparency = 0.55
		TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		if event.kind == "spike" then
			popup("SPIKES!", Theme.red)
		end
	end
end

local function onState(state: Payloads.RunState)
	if state.cops ~= shownCops then
		shownCops = state.cops
		cops.Text = `COPS: {state.cops}`
		Widgets.pop(cops, 1.22)
		plusOne.TextTransparency = 0
		Widgets.pop(plusOne, 1.5)
		TweenService:Create(plusOne, TweenInfo.new(0.75), { TextTransparency = 1 }):Play()
	end
	clock.Text = Format.clock(state.seconds)
	cash.Text = Format.cash(state.cash)
	combo.Text = if state.combo > 0 then `COMBO x{string.format("%.1f", state.multiplier)}` else ""
	setHealth(state.health / state.maxHealth)
	-- Aparece cuando la horda ya está encima.
	busted.Visible = state.gap < 0.5
	setBusted(1 - state.gap)
end

local function updateTouch()
	local preferred = UserInputService.PreferredInput
	touch.Visible = preferred == Enum.PreferredInput.Touch
	nitroLabel.Text = if preferred == Enum.PreferredInput.KeyboardAndMouse
		then "NITRO  [SPACE]"
		elseif preferred == Enum.PreferredInput.Gamepad then "NITRO  [A]"
		else "NITRO"
end

function HudController.init()
	root = Screen.layer("RunHud", 2)
	root.Visible = false
	flash = Widgets.frame(
		root,
		{ size = UDim2.fromScale(1.2, 1.2), position = UDim2.fromScale(-0.1, -0.1) }
	)
	flash.BackgroundColor3 = Theme.red
	flash.BackgroundTransparency = 1
	buildTop()
	buildBars()
	buildActive()
	popups = Widgets.frame(root, {
		size = UDim2.fromOffset(460, 220),
		position = UDim2.new(0.5, 260, 0.34, 0),
		anchor = Vector2.new(0.5, 0),
	})
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = popups
	buildTouch()
	Widgets.button(
		root,
		{ size = UDim2.fromOffset(110, 44), position = UDim2.fromOffset(20, 66) },
		"QUIT",
		Theme.violet,
		18,
		RunController.quit
	)
	updateTouch()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateTouch)
	RunController.stateChanged.connect(onState)
	RunController.happened.connect(onEvent)
	RunController.phaseChanged.connect(function(phase)
		root.Visible = phase == "driving"
		if phase == "loading" then
			shownCops = 0
			cops.Text = "COPS: 0"
			cash.Text = "$0"
			combo.Text = ""
			clock.Text = "0:00"
			setHealth(1)
			busted.Visible = false
			banner.Text = EventController.get().banner
		end
	end)
	EventController.changed.connect(function(event)
		banner.Text = event.banner
	end)
end

function HudController.start()
	RunService.RenderStepped:Connect(function()
		local motion = RunController.motion()
		if root.Visible and motion then
			setNitro(motion.nitro)
			active.Text = describePowers(motion.powers)
		end
	end)
end

return HudController
