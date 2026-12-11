--!strict
-- Rebirth y árbol de tokens.

local Config = require("../config/Rebirth")
local ProfileSchema = require("./ProfileSchema")

local Rebirth = {}

function Rebirth.requirement(rebirths: number): number
	return math.floor(Config.baseRequirement * Config.requirementGrowth ^ rebirths)
end

function Rebirth.tokensFor(rebirths: number): number
	return Config.tokensBase + math.floor(rebirths / 2)
end

-- Resetea plata y mejoras. Autos, zonas, cosméticos y récords se conservan.
function Rebirth.perform(data: ProfileSchema.ProfileData): boolean
	if data.cash < Rebirth.requirement(data.rebirths) then
		return false
	end
	data.tokens += Rebirth.tokensFor(data.rebirths)
	data.rebirths += 1
	data.cash = 0
	for _, car in data.cars do
		car.upgrades = {}
	end
	return true
end

function Rebirth.nodeCost(id: string, level: number): number?
	local node = Config.node(id)
	if not node or level >= node.maxLevel then
		return nil
	end
	return node.cost + node.costStep * level
end

function Rebirth.buyNode(data: ProfileSchema.ProfileData, id: string): boolean
	local level = data.rebirthTree[id] or 0
	local cost = Rebirth.nodeCost(id, level)
	if not cost or data.tokens < cost then
		return false
	end
	data.tokens -= cost
	data.rebirthTree[id] = level + 1
	return true
end

return Rebirth
