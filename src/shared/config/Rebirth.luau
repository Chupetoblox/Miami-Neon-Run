--!strict
-- Rebirth: resetea plata y mejoras a cambio de tokens y un multiplicador permanente.

export type Node = {
	id: string,
	name: string,
	description: string,
	cost: number,
	costStep: number,
	maxLevel: number,
	perLevel: number,
}

local Rebirth = {}

Rebirth.baseRequirement = 25000
Rebirth.requirementGrowth = 2.6
Rebirth.multiplierPerRebirth = 0.5
Rebirth.tokensBase = 2

Rebirth.tree = {
	{
		id = "fortune",
		name = "Fortune",
		description = "+10% cash",
		cost = 1,
		costStep = 1,
		maxLevel = 10,
		perLevel = 0.1,
	},
	{
		id = "chassis",
		name = "Reinforced Chassis",
		description = "+10% armor",
		cost = 1,
		costStep = 1,
		maxLevel = 5,
		perLevel = 0.1,
	},
	{
		id = "afterburn",
		name = "Afterburner",
		description = "+12% nitro recharge",
		cost = 2,
		costStep = 1,
		maxLevel = 5,
		perLevel = 0.12,
	},
	{
		id = "rental",
		name = "Rental Empire",
		description = "+2h offline cap",
		cost = 2,
		costStep = 2,
		maxLevel = 4,
		perLevel = 2,
	},
} :: { Node }

local byId: { [string]: Node } = {}
for _, node in Rebirth.tree do
	byId[node.id] = node
end

function Rebirth.node(id: string): Node?
	return byId[id]
end

return Rebirth
