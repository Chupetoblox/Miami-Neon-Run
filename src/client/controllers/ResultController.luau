--!strict
-- Después del choque: oferta de Continue y resumen de la run con "Again".

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.config.Cars)
local Monetization = require(Shared.config.Monetization)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Format = require(Shared.util.Format)
local ClientNet = require(script.Parent.Parent.net.ClientNet)
local Screen = require(script.Parent.Parent.ui.Screen)
local Theme = require(script.Parent.Parent.ui.Theme)
local Widgets = require(script.Parent.Parent.ui.Widgets)
local ShopPanel = require(script.Parent.Parent.ui.panels.ShopPanel)
local RunController = require(script.Parent.RunController)

-- Segundos de choque en cámara lenta antes de mostrar nada.
local CRASH_SECONDS = 1.7

local ResultController = {}

ResultController.name = "ResultController"

local root: Frame
local card: Frame? = nil
local downedAt = 0
-- Cambia en cada pantalla nueva para descartar demoras viejas.
local generation = 0

local TITLES: { [string]: string } = {
	wrecked = "WRECKED!",
	busted = "BUSTED!",
	quit = "RUN OVER",
	cheat = "RUN VOIDED",
}

local function clear()
	generation += 1
	GuiService.SelectedObject = nil
	if card then
		card:Destroy()
		card = nil
	end
end

local function newCard(width: number, height: number): Frame
	clear()
	local panel = Widgets.panel(root, {
		size = UDim2.fromOffset(width, height),
		position = UDim2.fromScale(0.5, 0.52),
		anchor = Vector2.new(0.5, 0.5),
	})
	card = panel
	Widgets.pop(panel, 0.75)
	return panel
end

local function focus(button: GuiButton)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = button
	end
end

local function showContinue(info: Payloads.RunDown)
	local panel = newCard(520, 350)
	Widgets.text(
		panel,
		{ size = UDim2.new(1, 0, 0, 60), position = UDim2.fromOffset(0, 18) },
		TITLES[info.reason] or "DOWN!",
		46,
		{ font = Theme.title, color = Theme.pink }
	)
	local message = if info.recordGap
		then if info.recordGap == 0
			then "You tied your record. Beat it?"
			else `Only {info.recordGap}s from your record!`
		else `You lasted {Format.clock(info.seconds)}. Keep going?`
	Widgets.text(
		panel,
		{ size = UDim2.new(1, -40, 0, 34), position = UDim2.fromOffset(20, 86) },
		message,
		22,
		{ color = Theme.gold }
	)
	local product = assert(Monetization.product(info.productKey), "unknown continue product")
	local label = if info.owned > 0
		then "CONTINUE (owned)"
		else `CONTINUE  {ShopPanel.price(product.price)}`
	local accept = Widgets.button(
		panel,
		{
			size = UDim2.fromOffset(420, 84),
			position = UDim2.new(0.5, 0, 0, 132),
			anchor = Vector2.new(0.5, 0),
		},
		label,
		Theme.green:Lerp(Theme.ink, 0.2),
		32,
		function()
			ClientNet.send(Remotes.continueRun)
		end
	)
	Widgets.text(
		panel,
		{ size = UDim2.new(1, -40, 0, 22), position = UDim2.fromOffset(20, 222) },
		"Full repair, cops around you cleared. Once per run; ranks show it.",
		15,
		{ color = Theme.muted }
	)
	-- La barra refleja el plazo real que da el server.
	local timer, set = Widgets.bar(panel, {
		size = UDim2.fromOffset(420, 10),
		position = UDim2.new(0.5, 0, 0, 254),
		anchor = Vector2.new(0.5, 0),
	}, Theme.cyan)
	set(1)
	local fill = timer:FindFirstChildOfClass("Frame") :: Frame
	local remaining = math.max(0, info.window - CRASH_SECONDS)
	TweenService:Create(
		fill,
		TweenInfo.new(remaining, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(0, 1) }
	):Play()
	Widgets.button(
		panel,
		{
			size = UDim2.fromOffset(220, 50),
			position = UDim2.new(0.5, 0, 0, 278),
			anchor = Vector2.new(0.5, 0),
		},
		"No thanks",
		Theme.violet,
		20,
		function()
			ClientNet.send(Remotes.declineContinue)
		end
	)
	focus(accept)
end

local function stat(panel: Frame, x: number, value: string, caption: string, color: Color3)
	local box = Widgets.frame(
		panel,
		{ size = UDim2.fromOffset(170, 80), position = UDim2.fromOffset(x, 200) }
	)
	box.BackgroundTransparency = 0
	box.BackgroundColor3 = Theme.row
	Widgets.corner(box, 12)
	Widgets.text(
		box,
		{ size = UDim2.new(1, 0, 0, 40), position = UDim2.fromOffset(0, 10) },
		value,
		32,
		{ font = Theme.number, color = color }
	)
	Widgets.text(
		box,
		{ size = UDim2.new(1, 0, 0, 20), position = UDim2.fromOffset(0, 52) },
		caption,
		15,
		{ color = Theme.muted }
	)
end

local function showSummary(summary: Payloads.RunEnded)
	local panel = newCard(600, 470)
	Widgets.text(
		panel,
		{ size = UDim2.new(1, 0, 0, 40), position = UDim2.fromOffset(0, 14) },
		TITLES[summary.reason] or "RUN OVER",
		30,
		{ font = Theme.title, color = Theme.pink }
	)
	Widgets.text(
		panel,
		{ size = UDim2.new(1, 0, 0, 84), position = UDim2.fromOffset(0, 54) },
		Format.clock(summary.seconds),
		80,
		{ font = Theme.number, color = Theme.cyan, outline = true }
	)
	local record = if summary.newRecord
		then "★ NEW RECORD! ★"
		else `Record {Format.clock(summary.best)}`
	local line = Widgets.text(
		panel,
		{ size = UDim2.new(1, 0, 0, 34), position = UDim2.fromOffset(0, 146) },
		record,
		26,
		{ font = Theme.number, color = if summary.newRecord then Theme.gold else Theme.muted }
	)
	if summary.newRecord then
		Widgets.pop(line, 1.8)
	end
	stat(panel, 30, tostring(summary.cops), "cops chasing", Theme.red)
	stat(panel, 215, tostring(summary.evaded), "cops evaded", Theme.cyan)
	stat(panel, 400, Format.cash(summary.cash), "cash earned", Theme.green)
	local extra = `{summary.nearMisses} near misses · {summary.jumps} jumps`
	for _, id in summary.unlockedCars do
		local car = Cars.get(id)
		if car then
			extra = `SECRET CAR UNLOCKED: {car.name}!`
		end
	end
	Widgets.text(
		panel,
		{ size = UDim2.new(1, 0, 0, 28), position = UDim2.fromOffset(0, 290) },
		extra,
		18,
		{ color = Theme.gold }
	)
	local again = Widgets.button(
		panel,
		{
			size = UDim2.fromOffset(540, 86),
			position = UDim2.new(0.5, 0, 0, 326),
			anchor = Vector2.new(0.5, 0),
		},
		"AGAIN!",
		Theme.pink,
		46,
		function()
			clear()
			RunController.play()
		end
	)
	Widgets.button(
		panel,
		{
			size = UDim2.fromOffset(260, 38),
			position = UDim2.new(0.5, 0, 0, 420),
			anchor = Vector2.new(0.5, 0),
		},
		"Back to garage",
		Theme.violet,
		18,
		function()
			clear()
			RunController.backToGarage()
		end
	)
	focus(again)
end

-- Espera a que se vea el choque antes de tapar la pantalla.
local function afterCrash(action: () -> ())
	clear()
	local mine = generation
	task.delay(math.max(0, downedAt + CRASH_SECONDS - os.clock()), function()
		if generation == mine then
			action()
		end
	end)
end

function ResultController.init()
	root = Screen.layer("Results", 4)
	RunController.downed.connect(function(info)
		downedAt = os.clock()
		afterCrash(function()
			showContinue(info)
		end)
	end)
	RunController.ended.connect(function(summary)
		afterCrash(function()
			showSummary(summary)
		end)
	end)
	RunController.phaseChanged.connect(function(phase)
		if phase == "driving" or phase == "hub" or phase == "loading" then
			clear()
		end
	end)
	-- Atajo de teclado para repetir al instante.
	UserInputService.InputBegan:Connect(function(input, processed)
		if
			not processed
			and input.KeyCode == Enum.KeyCode.R
			and RunController.phase() == "results"
			and card
		then
			clear()
			RunController.play()
		end
	end)
end

return ResultController
