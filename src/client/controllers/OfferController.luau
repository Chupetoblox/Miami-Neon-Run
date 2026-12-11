--!strict
--[[
	Ofertas en momentos naturales (primera run, récord, zona nueva) y avisos cortos.
	Siempre se pueden cerrar, sin cuentas regresivas ni textos que apuren.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Monetization = require(Shared.config.Monetization)
local Zones = require(Shared.config.Zones)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Format = require(Shared.util.Format)
local ClientNet = require(script.Parent.Parent.net.ClientNet)
local Screen = require(script.Parent.Parent.ui.Screen)
local Theme = require(script.Parent.Parent.ui.Theme)
local Widgets = require(script.Parent.Parent.ui.Widgets)
local ShopPanel = require(script.Parent.Parent.ui.panels.ShopPanel)
local Actions = require(script.Parent.Parent.ui.panels.Actions)
local ProfileController = require(script.Parent.ProfileController)
local RunController = require(script.Parent.RunController)

-- La oferta espera a que el resumen ya se haya visto.
local OFFER_DELAY = 3

local OfferController = {}

OfferController.name = "OfferController"

local root: Frame
local card: Frame? = nil
local toasts: Frame
local offlineShown = false

local function close()
	if card then
		card:Destroy()
		card = nil
	end
end

function OfferController.toast(text: string, color: Color3)
	local box = Widgets.panel(toasts, { size = UDim2.fromOffset(640, 56) }, color)
	Widgets.text(
		box,
		{ size = UDim2.new(1, -20, 1, 0), position = UDim2.fromOffset(10, 0) },
		text,
		20,
		{ color = color, wrap = true }
	)
	Widgets.pop(box, 0.7)
	task.delay(4, function()
		box:Destroy()
	end)
end

type Content = {
	title: string,
	body: string,
	button: string,
	color: Color3,
	accept: () -> (),
}

local function show(content: Content)
	close()
	local panel = Widgets.panel(root, {
		size = UDim2.fromOffset(330, 330),
		position = UDim2.new(1, 40, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
	}, Theme.gold)
	card = panel
	Widgets.text(
		panel,
		{ size = UDim2.new(1, -30, 0, 70), position = UDim2.fromOffset(15, 16) },
		content.title,
		24,
		{ font = Theme.title, color = Theme.gold, wrap = true }
	)
	Widgets.text(
		panel,
		{ size = UDim2.new(1, -36, 0, 96), position = UDim2.fromOffset(18, 94) },
		content.body,
		19,
		{ wrap = true }
	)
	Widgets.button(
		panel,
		{
			size = UDim2.fromOffset(280, 68),
			position = UDim2.new(0.5, 0, 0, 198),
			anchor = Vector2.new(0.5, 0),
		},
		content.button,
		content.color,
		24,
		function()
			close()
			content.accept()
		end
	)
	Widgets.button(panel, {
		size = UDim2.fromOffset(160, 38),
		position = UDim2.new(0.5, 0, 0, 278),
		anchor = Vector2.new(0.5, 0),
	}, "Not now", Theme.violet, 17, close)
	TweenService:Create(
		panel,
		TweenInfo.new(0.4, Enum.EasingStyle.Back),
		{ Position = UDim2.new(1, -16, 0.5, 0) }
	):Play()
end

local function buyContent(key: string, title: string, body: string): Content
	local product = assert(Monetization.product(key), "unknown product")
	return {
		title = title,
		body = body,
		button = ShopPanel.price(product.price),
		color = Theme.green:Lerp(Theme.ink, 0.2),
		accept = function()
			Actions.buy("product", key)
		end,
	}
end

local function contentFor(offer: Payloads.Offer): Content?
	if offer.kind == "starterPack" then
		local product = assert(Monetization.product("starterPack"), "no starter pack")
		return buyContent("starterPack", "STARTER PACK", product.description)
	elseif offer.kind == "zone" then
		local zone = offer.zoneId and Zones.get(offer.zoneId)
		local name = if zone then zone.name else "A new zone"
		return buyContent(
			"boost",
			"NEW ZONE!",
			`{name} is open. Want 2x cash for 15 minutes while you explore it?`
		)
	end
	return {
		title = "NEW RECORD!",
		body = "Show it off: paints, underglow and trails for your ride.",
		button = "SEE STYLES",
		color = Theme.pink,
		accept = function()
			ShopPanel.open(ProfileController.get, 3)
		end,
	}
end

local function onOffer(offer: Payloads.Offer)
	local content = contentFor(offer)
	if not content then
		return
	end
	task.delay(if offer.kind == "zone" then 0.5 else OFFER_DELAY, function()
		local phase = RunController.phase()
		if phase == "results" or phase == "hub" then
			show(content :: Content)
		end
	end)
end

function OfferController.init()
	root = Screen.layer("Offers", 6)
	toasts = Widgets.frame(root, {
		size = UDim2.fromOffset(640, 200),
		position = UDim2.new(0.5, 0, 0, 108),
		anchor = Vector2.new(0.5, 0),
	})
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = toasts
	ClientNet.listen(Remotes.offer, onOffer)
	ClientNet.listen(Remotes.notice, function(notice: { kind: string })
		if notice.kind == "rebirth" then
			OfferController.toast("REBIRTH! Your cash multiplier went up.", Theme.pink)
		else
			OfferController.toast("This item is not on sale yet.", Theme.muted)
		end
	end)
	RunController.phaseChanged.connect(function(phase)
		if phase == "driving" or phase == "loading" then
			close()
		end
	end)
	ProfileController.changed.connect(function(profile)
		if not offlineShown then
			offlineShown = true
			if profile.offlineCash > 0 then
				OfferController.toast(
					`Your rental garage earned {Format.cash(profile.offlineCash)} while you were away!`,
					Theme.green
				)
			end
		end
	end)
end

return OfferController
