--!strict
--[[
	Catálogo de pagos con Robux. Los `id` quedan en 0 hasta crear cada pase y producto
	en el Creator Hub (ver docs/MONETIZATION.md). Con id 0 no se vende nada en un server
	real; en Studio la compra se simula para poder probar la entrega.
	No hay ningún ítem aleatorio pago.
]]

export type Pass = {
	key: string,
	id: number,
	name: string,
	description: string,
	price: number,
}

export type Grant = {
	cash: number?,
	continues: number?,
	boostSeconds: number?,
	missionSkip: boolean?,
	cosmetics: { string }?,
	starterPack: boolean?,
}

export type Product = {
	key: string,
	id: number,
	name: string,
	description: string,
	price: number,
	grant: Grant,
}

local Monetization = {}

Monetization.passes = {
	{
		key = "doubleCash",
		id = 0,
		name = "2x Cash",
		description = "Double every dollar you earn, forever.",
		price = 199,
	},
	{
		key = "vipGarage",
		id = 0,
		name = "VIP Garage",
		description = "Gold VIP spot with a second car on display.",
		price = 149,
	},
	{
		key = "autoCollect",
		id = 0,
		name = "Auto Collect",
		description = "Giant cash magnet on every car.",
		price = 129,
	},
	{
		key = "nitroPlus",
		id = 0,
		name = "Nitro+",
		description = "Your nitro recharges twice as fast.",
		price = 99,
	},
	{
		key = "underglowPack",
		id = 0,
		name = "Neon Underglow Pack",
		description = "Unlocks every underglow color. Cosmetic.",
		price = 79,
	},
} :: { Pass }

Monetization.products = {
	-- Continue con precio escalonado según cuánto duró la run.
	{
		key = "continueSmall",
		id = 0,
		name = "Continue",
		description = "Repair and keep running.",
		price = 19,
		grant = { continues = 1 },
	},
	{
		key = "continueMedium",
		id = 0,
		name = "Continue",
		description = "Repair and keep running.",
		price = 39,
		grant = { continues = 1 },
	},
	{
		key = "continueLarge",
		id = 0,
		name = "Continue",
		description = "Repair and keep running.",
		price = 79,
		grant = { continues = 1 },
	},
	{
		key = "cashSmall",
		id = 0,
		name = "Cash Stack",
		description = "$5,000",
		price = 49,
		grant = { cash = 5000 },
	},
	{
		key = "cashMedium",
		id = 0,
		name = "Cash Briefcase",
		description = "$28,000 · 40% more per Robux",
		price = 199,
		grant = { cash = 28000 },
	},
	{
		key = "cashLarge",
		id = 0,
		name = "Cash Vault",
		description = "$140,000 · 95% more per Robux",
		price = 699,
		grant = { cash = 140000 },
	},
	{
		key = "boost",
		id = 0,
		name = "2x Boost · 15 min",
		description = "Double cash for 15 minutes of play.",
		price = 59,
		grant = { boostSeconds = 900 },
	},
	{
		key = "skipMissions",
		id = 0,
		name = "New Missions Now",
		description = "Get a fresh set of daily missions.",
		price = 29,
		grant = { missionSkip = true },
	},
	{
		key = "starterPack",
		id = 0,
		name = "Starter Pack",
		description = "$12,000 + Sunset Chrome paint + Hot Pink underglow. One time only.",
		price = 99,
		grant = {
			cash = 12000,
			cosmetics = { "skin_sunsetchrome", "glow_hotpink" },
			starterPack = true,
		},
	},
} :: { Product }

-- Segundos de run a partir de los cuales el Continue sube de escalón.
Monetization.continueTiers = {
	{ fromSeconds = 0, productKey = "continueSmall" },
	{ fromSeconds = 60, productKey = "continueMedium" },
	{ fromSeconds = 150, productKey = "continueLarge" },
}

local passes: { [string]: Pass } = {}
for _, pass in Monetization.passes do
	passes[pass.key] = pass
end

local products: { [string]: Product } = {}
for _, product in Monetization.products do
	products[product.key] = product
end

function Monetization.pass(key: string): Pass?
	return passes[key]
end

function Monetization.product(key: string): Product?
	return products[key]
end

function Monetization.continueProduct(seconds: number): string
	local key = Monetization.continueTiers[1].productKey
	for _, tier in Monetization.continueTiers do
		if seconds >= tier.fromSeconds then
			key = tier.productKey
		end
	end
	return key
end

return Monetization
