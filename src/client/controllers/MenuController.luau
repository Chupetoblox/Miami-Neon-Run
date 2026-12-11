--!strict
-- Pantalla del garage: plata, botón de manejar y acceso a cada ventana.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Missions = require(Shared.config.Missions)
local Zones = require(Shared.config.Zones)
local Rebirth = require(Shared.logic.Rebirth)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Format = require(Shared.util.Format)
local ClientNet = require(script.Parent.Parent.net.ClientNet)
local Screen = require(script.Parent.Parent.ui.Screen)
local Theme = require(script.Parent.Parent.ui.Theme)
local Widgets = require(script.Parent.Parent.ui.Widgets)
local Modal = require(script.Parent.Parent.ui.Modal)
local GaragePanel = require(script.Parent.Parent.ui.panels.GaragePanel)
local ShopPanel = require(script.Parent.Parent.ui.panels.ShopPanel)
local ProgressPanels = require(script.Parent.Parent.ui.panels.ProgressPanels)
local EventController = require(script.Parent.EventController)
local ProfileController = require(script.Parent.ProfileController)
local RunController = require(script.Parent.RunController)

local MenuController = {}

MenuController.name = "MenuController"

local root: Frame
local cash: TextLabel
local detail: TextLabel
local zoneLabel: TextLabel
local banner: TextLabel
local badges: { [string]: Frame } = {}
local leaderboard: Payloads.Leaderboard = { server = {}, global = {} }
local lastCash = 0

local function openGarage()
	GaragePanel.open(ProfileController.get, 1)
end

local function openShop()
	ShopPanel.open(ProfileController.get, 1)
end

local function play()
	Modal.close()
	RunController.play()
end

local function menuButton(
	order: number,
	id: string,
	text: string,
	color: Color3,
	onActivated: () -> ()
)
	local button = Widgets.button(root, {
		size = UDim2.fromOffset(150, 62),
		position = UDim2.fromOffset(20, 180 + (order - 1) * 74),
	}, text, color, 20, onActivated)
	local badge = Widgets.frame(button, {
		size = UDim2.fromOffset(22, 22),
		position = UDim2.new(1, -6, 0, -8),
		anchor = Vector2.new(0.5, 0),
	})
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Theme.red
	badge.Visible = false
	Widgets.corner(badge, 11)
	badges[id] = badge
end

local function build()
	local wallet = Widgets.panel(
		root,
		{ size = UDim2.fromOffset(270, 92), position = UDim2.fromOffset(20, 66) }
	)
	cash = Widgets.text(
		wallet,
		{ size = UDim2.new(1, -28, 0, 46), position = UDim2.fromOffset(16, 8) },
		"$0",
		40,
		{ font = Theme.number, color = Theme.green, align = Enum.TextXAlignment.Left }
	)
	detail = Widgets.text(
		wallet,
		{ size = UDim2.new(1, -28, 0, 24), position = UDim2.fromOffset(16, 56) },
		"",
		16,
		{ color = Theme.muted, align = Enum.TextXAlignment.Left }
	)
	menuButton(1, "garage", "GARAGE", Theme.cyan:Lerp(Theme.ink, 0.25), openGarage)
	menuButton(2, "shop", "SHOP", Theme.gold:Lerp(Theme.ink, 0.3), openShop)
	menuButton(3, "missions", "MISSIONS", Theme.violet, function()
		ProgressPanels.openMissions(ProfileController.get)
	end)
	menuButton(4, "rebirth", "REBIRTH", Theme.pink:Lerp(Theme.ink, 0.15), function()
		ProgressPanels.openRebirth(ProfileController.get)
	end)
	menuButton(5, "ranks", "RANKS", Theme.violet:Lerp(Theme.ink, 0.2), function()
		ProgressPanels.openRanks(function()
			return leaderboard
		end)
	end)
	Widgets.button(root, {
		size = UDim2.fromOffset(340, 100),
		position = UDim2.new(0.5, 0, 1, -54),
		anchor = Vector2.new(0.5, 1),
	}, "DRIVE!", Theme.pink, 52, play)
	zoneLabel = Widgets.text(root, {
		size = UDim2.fromOffset(520, 28),
		position = UDim2.new(0.5, 0, 1, -18),
		anchor = Vector2.new(0.5, 1),
	}, "", 20, { outline = true, color = Theme.cyan })
	Widgets.button(
		root,
		{
			size = UDim2.fromOffset(120, 60),
			position = UDim2.new(0.5, 250, 1, -74),
			anchor = Vector2.new(0.5, 1),
		},
		"ZONES",
		Theme.violet,
		20,
		function()
			GaragePanel.open(ProfileController.get, 3)
		end
	)
	banner = Widgets.text(root, {
		size = UDim2.fromOffset(800, 30),
		position = UDim2.new(0.5, 0, 0, 70),
		anchor = Vector2.new(0.5, 0),
	}, "", 22, { color = Theme.gold, outline = true })
end

local function update(profile: Payloads.Profile)
	local data = profile.data
	cash.Text = Format.cash(data.cash)
	if data.cash > lastCash then
		Widgets.pop(cash, 1.2)
	end
	lastCash = data.cash
	detail.Text = `Best {Format.clock(data.bestSeconds)} · Rebirth {data.rebirths}`
	local zone = Zones.get(data.selectedZone)
	zoneLabel.Text = if zone then `{zone.name} · {zone.cashMultiplier}x cash` else ""
	local claimable = false
	for _, mission in data.missions do
		local template = Missions.get(mission.id)
		claimable = claimable
			or (template ~= nil and not mission.claimed and mission.progress >= template.goal)
	end
	badges.missions.Visible = claimable
	badges.rebirth.Visible = data.cash >= Rebirth.requirement(data.rebirths)
	Modal.refresh()
end

local function onPrompt(prompt: ProximityPrompt)
	if RunController.phase() ~= "hub" then
		return
	end
	local station = prompt:GetAttribute("Station")
	if station == "drive" then
		play()
	elseif station == "garage" then
		openGarage()
	elseif station == "shop" then
		openShop()
	elseif station == "cars" then
		GaragePanel.open(ProfileController.get, 2)
	end
end

function MenuController.init()
	root = Screen.layer("GarageHud", 3)
	build()
	ProfileController.changed.connect(update)
	ClientNet.listen(Remotes.leaderboard, function(board: Payloads.Leaderboard)
		leaderboard = board
	end)
	EventController.changed.connect(function(event)
		banner.Text = event.banner
	end)
	RunController.phaseChanged.connect(function(phase)
		root.Visible = phase == "hub"
		ProximityPromptService.Enabled = phase == "hub"
		if phase ~= "hub" then
			Modal.close()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(onPrompt)
end

return MenuController
