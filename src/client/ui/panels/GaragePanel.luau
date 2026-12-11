--!strict
-- Autos, mejoras del auto equipado y zonas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.config.Cars)
local Upgrades = require(Shared.config.Upgrades)
local Zones = require(Shared.config.Zones)
local Economy = require(Shared.logic.Economy)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Format = require(Shared.util.Format)
local Theme = require(script.Parent.Parent.Theme)
local Widgets = require(script.Parent.Parent.Widgets)
local Modal = require(script.Parent.Parent.Modal)
local Actions = require(script.Parent.Actions)

local GaragePanel = {}

-- Botón de compra: verde si alcanza la plata, apagado si no.
local function priceButton(row: Frame, price: number, cash: number, onBuy: () -> ())
	local affordable = cash >= price
	Widgets.rowButton(
		row,
		Format.cash(price),
		if affordable then Theme.green:Lerp(Theme.ink, 0.25) else Theme.row:Lerp(Theme.ink, 0.2),
		onBuy
	)
end

local function upgrades(list: ScrollingFrame, profile: Payloads.Profile)
	local data = profile.data
	local car = assert(Cars.get(data.equippedCar), "equipped car missing")
	local save = data.cars[car.id]
	for order, upgrade in Upgrades.list do
		local level = save.upgrades[upgrade.id] or 0
		local bonus = math.floor(level * upgrade.perLevel * 100 + 0.5)
		local row = Widgets.row(
			list,
			order,
			`{upgrade.name}  Lv {level}/{upgrade.maxLevel}`,
			`{car.name} · +{bonus}% now`,
			Theme.cyan
		)
		local cost = Economy.upgradeCost(upgrade.id, level)
		if cost then
			priceButton(row, cost, data.cash, function()
				Actions.send(Remotes.buyUpgrade, { carId = car.id, upgradeId = upgrade.id })
			end)
		else
			Widgets.rowButton(row, "MAXED", Theme.violet, nil)
		end
	end
end

local function cars(list: ScrollingFrame, profile: Payloads.Profile)
	local data = profile.data
	for order, car in Cars.list do
		local color = Theme.rarity[car.rarity]
		local detail =
			`{car.rarity} · Speed {car.topSpeed} · Armor {car.armor} · {car.perk.label}`
		local row = Widgets.row(list, order, car.name, detail, color)
		if data.equippedCar == car.id then
			Widgets.rowButton(row, "DRIVING", Theme.pink, nil)
		elseif data.cars[car.id] then
			Widgets.rowButton(row, "SELECT", Theme.cyan:Lerp(Theme.ink, 0.3), function()
				Actions.send(Remotes.equipCar, car.id)
			end)
		elseif car.unlock then
			local zone = assert(Zones.get(car.unlock.zone), "unlock zone missing")
			Widgets.rowButton(
				row,
				`Survive {car.unlock.seconds}s\nin {zone.name}`,
				Theme.violet,
				nil
			).TextSize =
				15
		else
			priceButton(row, car.price, data.cash, function()
				Actions.send(Remotes.buyCar, car.id)
			end)
		end
	end
end

local function zones(list: ScrollingFrame, profile: Payloads.Profile)
	local data = profile.data
	for order, zone in Zones.list do
		local color = Color3.fromRGB(zone.accent[1], zone.accent[2], zone.accent[3])
		local row = Widgets.row(list, order, zone.name, `{zone.cashMultiplier}x cash`, color)
		if data.selectedZone == zone.id then
			Widgets.rowButton(row, "SELECTED", Theme.pink, nil)
		elseif data.zones[zone.id] then
			Widgets.rowButton(row, "GO HERE", Theme.cyan:Lerp(Theme.ink, 0.3), function()
				Actions.send(Remotes.selectZone, zone.id)
			end)
		else
			priceButton(row, zone.price, data.cash, function()
				Actions.send(Remotes.buyZone, zone.id)
			end)
		end
	end
end

function GaragePanel.open(profile: () -> Payloads.Profile?, tab: number?)
	local function with(render: (ScrollingFrame, Payloads.Profile) -> ()): (ScrollingFrame) -> ()
		return function(list)
			local current = profile()
			if current then
				render(list, current)
			end
		end
	end
	Modal.open({
		title = "GARAGE",
		tabs = {
			{ name = "UPGRADES", render = with(upgrades) },
			{ name = "CARS", render = with(cars) },
			{ name = "ZONES", render = with(zones) },
		},
	}, tab)
end

return GaragePanel
