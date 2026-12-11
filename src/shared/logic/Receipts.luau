--!strict
-- Entrega de compras: cada recibo se aplica una sola vez.

local Monetization = require("../config/Monetization")
local Cosmetics = require("../config/Cosmetics")
local Missions = require("./Missions")
local ProfileSchema = require("./ProfileSchema")

local KEPT = 200
-- Si llega la compra de un cosmético que ya tiene, se compensa con plata.
local DUPLICATE_CASH_PER_ROBUX = 80

export type Purchase = { kind: "product", key: string } | { kind: "cosmetic", id: string }

local Receipts = {}

function Receipts.has(data: ProfileSchema.ProfileData, purchaseId: string): boolean
	return table.find(data.receipts, purchaseId) ~= nil
end

local function remember(data: ProfileSchema.ProfileData, purchaseId: string)
	table.insert(data.receipts, purchaseId)
	while #data.receipts > KEPT do
		table.remove(data.receipts, 1)
	end
end

local function grantCosmetic(data: ProfileSchema.ProfileData, id: string): boolean
	local cosmetic = Cosmetics.get(id)
	if not cosmetic then
		return false
	end
	if data.cosmetics[id] then
		data.cash += (cosmetic.robux or 0) * DUPLICATE_CASH_PER_ROBUX
	else
		data.cosmetics[id] = true
		data.equipped[cosmetic.slot] = id
	end
	return true
end

local function grantProduct(
	data: ProfileSchema.ProfileData,
	key: string,
	userId: number,
	now: number
): boolean
	local product = Monetization.product(key)
	if not product then
		return false
	end
	local grant = product.grant
	data.cash += grant.cash or 0
	data.continues += grant.continues or 0
	data.boostSeconds += grant.boostSeconds or 0
	if grant.missionSkip then
		Missions.skip(data, userId, now)
	end
	local cosmetics: { string } = grant.cosmetics or ({} :: { string })
	for _, id in cosmetics do
		grantCosmetic(data, id)
	end
	if grant.starterPack then
		data.starterPackBought = true
	end
	return true
end

--[[
	Aplica la compra. Devuelve "granted" la primera vez, "duplicate" si ese recibo ya
	estaba y "unknown" si el producto no existe (no se debe confirmar).
]]
function Receipts.apply(
	data: ProfileSchema.ProfileData,
	purchaseId: string,
	purchase: Purchase,
	userId: number,
	now: number
): "granted" | "duplicate" | "unknown"
	if Receipts.has(data, purchaseId) then
		return "duplicate"
	end
	local ok = false
	if purchase.kind == "product" then
		ok = grantProduct(data, purchase.key, userId, now)
	else
		ok = grantCosmetic(data, purchase.id)
	end
	if not ok then
		return "unknown"
	end
	remember(data, purchaseId)
	return "granted"
end

-- Traduce el ProductId de Roblox a lo que hay que entregar.
function Receipts.lookup(productId: number): Purchase?
	if productId <= 0 then
		return nil
	end
	for _, product in Monetization.products do
		if product.id == productId then
			return { kind = "product", key = product.key }
		end
	end
	for _, cosmetic in Cosmetics.list do
		if cosmetic.productId == productId then
			return { kind = "cosmetic", id = cosmetic.id }
		end
	end
	return nil
end

return Receipts
