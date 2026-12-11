--!strict
-- Tienda: passes, plata y boosts, y cosméticos. Todo con precio a la vista y sin azar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cosmetics = require(Shared.config.Cosmetics)
local Monetization = require(Shared.config.Monetization)
local Economy = require(Shared.logic.Economy)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Format = require(Shared.util.Format)
local Theme = require(script.Parent.Parent.Theme)
local Widgets = require(script.Parent.Parent.Widgets)
local Modal = require(script.Parent.Parent.Modal)
local Actions = require(script.Parent.Actions)

local ShopPanel = {}

local ROBUX = utf8.char(0xE002)

function ShopPanel.price(robux: number): string
	return `{ROBUX} {robux}`
end

local SLOT_NAMES: { [string]: string } = {
	skin = "Paint",
	underglow = "Underglow",
	trail = "Trail",
	horn = "Horn",
}

local function passes(list: ScrollingFrame, profile: Payloads.Profile)
	for order, pass in Monetization.passes do
		local row = Widgets.row(list, order, pass.name, pass.description, Theme.gold)
		if profile.passes[pass.key] then
			Widgets.rowButton(row, "OWNED", Theme.violet, nil)
		else
			Widgets.rowButton(
				row,
				ShopPanel.price(pass.price),
				Theme.green:Lerp(Theme.ink, 0.25),
				function()
					Actions.buy("pass", pass.key)
				end
			)
		end
	end
end

local function products(list: ScrollingFrame, profile: Payloads.Profile)
	local order = 0
	local keys = { "starterPack", "cashSmall", "cashMedium", "cashLarge", "boost", "skipMissions" }
	if profile.data.boostSeconds > 0 then
		order += 1
		Widgets.row(
			list,
			order,
			"2x Boost active",
			`{Format.clock(profile.data.boostSeconds)} of driving left`,
			Theme.green
		)
	end
	for _, key in keys do
		local product = assert(Monetization.product(key), "unknown product")
		if not (product.grant.starterPack and profile.data.starterPackBought) then
			order += 1
			local row = Widgets.row(
				list,
				order,
				product.name,
				product.description,
				if key == "starterPack" then Theme.pink else Theme.green
			)
			Widgets.rowButton(
				row,
				ShopPanel.price(product.price),
				Theme.green:Lerp(Theme.ink, 0.25),
				function()
					Actions.buy("product", key)
				end
			)
		end
	end
end

local function cosmetics(list: ScrollingFrame, profile: Payloads.Profile)
	for order, item in Cosmetics.list do
		local color = Color3.fromRGB(item.color[1], item.color[2], item.color[3])
		local row =
			Widgets.row(list, order, item.name, `{SLOT_NAMES[item.slot]} · cosmetic only`, color)
		if Economy.owns(profile.data, item.id, profile.perks) then
			local on = profile.data.equipped[item.slot] == item.id
			Widgets.rowButton(
				row,
				if on then "EQUIPPED" else "EQUIP",
				if on then Theme.pink else Theme.cyan:Lerp(Theme.ink, 0.3),
				function()
					Actions.send(Remotes.toggleCosmetic, item.id)
				end
			)
		elseif item.cash then
			local price = item.cash
			Widgets.rowButton(
				row,
				Format.cash(price),
				if profile.data.cash >= price
					then Theme.green:Lerp(Theme.ink, 0.25)
					else Theme.row:Lerp(Theme.ink, 0.2),
				function()
					Actions.send(Remotes.buyCosmetic, item.id)
				end
			)
		else
			Widgets.rowButton(
				row,
				ShopPanel.price(item.robux or 0),
				Theme.green:Lerp(Theme.ink, 0.25),
				function()
					Actions.buy("cosmetic", item.id)
				end
			)
		end
	end
end

function ShopPanel.open(profile: () -> Payloads.Profile?, tab: number?)
	local function with(render: (ScrollingFrame, Payloads.Profile) -> ()): (ScrollingFrame) -> ()
		return function(list)
			local current = profile()
			if current then
				render(list, current)
			end
		end
	end
	Modal.open({
		title = "SHOP",
		tabs = {
			{ name = "PASSES", render = with(passes) },
			{ name = "CASH & BOOSTS", render = with(products) },
			{ name = "STYLE", render = with(cosmetics) },
		},
	}, tab)
end

return ShopPanel
