--!strict
-- Efectos de los game passes sobre el juego.

export type Perks = {
	cashMultiplier: number,
	magnetBonus: number,
	nitroRechargeMultiplier: number,
	vipGarage: boolean,
	underglowPack: boolean,
}

local Perks = {}

function Perks.from(owned: { [string]: boolean }): Perks
	return {
		cashMultiplier = if owned.doubleCash then 2 else 1,
		magnetBonus = if owned.autoCollect then 22 else 0,
		nitroRechargeMultiplier = if owned.nitroPlus then 2 else 1,
		vipGarage = owned.vipGarage == true,
		underglowPack = owned.underglowPack == true,
	}
end

Perks.none = Perks.from({})

return Perks
