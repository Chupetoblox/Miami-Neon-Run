--!strict
-- Mejoras por auto. Costo exponencial: base * growth ^ nivel.

export type Id = "speed" | "acceleration" | "handling" | "nitro" | "armor" | "magnet"

export type Upgrade = {
	id: Id,
	name: string,
	baseCost: number,
	growth: number,
	maxLevel: number,
	-- Fracción del stat base que suma cada nivel.
	perLevel: number,
}

local Upgrades = {}

Upgrades.list = {
	{
		id = "speed",
		name = "Top Speed",
		baseCost = 120,
		growth = 1.42,
		maxLevel = 20,
		perLevel = 0.025,
	},
	{
		id = "acceleration",
		name = "Acceleration",
		baseCost = 100,
		growth = 1.4,
		maxLevel = 20,
		perLevel = 0.035,
	},
	{
		id = "handling",
		name = "Handling",
		baseCost = 90,
		growth = 1.4,
		maxLevel = 20,
		perLevel = 0.02,
	},
	{
		id = "nitro",
		name = "Nitro Tank",
		baseCost = 140,
		growth = 1.43,
		maxLevel = 20,
		perLevel = 0.05,
	},
	{ id = "armor", name = "Armor", baseCost = 110, growth = 1.42, maxLevel = 20, perLevel = 0.07 },
	{
		id = "magnet",
		name = "Cash Magnet",
		baseCost = 80,
		growth = 1.38,
		maxLevel = 20,
		perLevel = 0.06,
	},
} :: { Upgrade }

local byId: { [string]: Upgrade } = {}
for _, upgrade in Upgrades.list do
	byId[upgrade.id] = upgrade
end

function Upgrades.get(id: string): Upgrade?
	return byId[id]
end

return Upgrades
