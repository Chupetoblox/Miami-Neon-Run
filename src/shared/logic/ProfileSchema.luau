--!strict
-- Esquema de datos persistentes, versionado y migrable.

export type CarSave = { upgrades: { [string]: number } }

export type MissionSave = { id: string, progress: number, claimed: boolean }

export type ProfileData = {
	version: number,
	cash: number,
	tokens: number,
	rebirths: number,
	rebirthTree: { [string]: number },
	cars: { [string]: CarSave },
	equippedCar: string,
	zones: { [string]: boolean },
	selectedZone: string,
	cosmetics: { [string]: boolean },
	equipped: { [string]: string },
	-- PurchaseId de las compras ya entregadas.
	receipts: { string },
	starterPackBought: boolean,
	-- Continue comprados y todavía sin usar.
	continues: number,
	-- Segundos de boost 2x que quedan (solo corre jugando).
	boostSeconds: number,
	bestSeconds: number,
	-- El récord se hizo usando un Continue (el ranking lo muestra).
	bestUsedContinue: boolean,
	totalRuns: number,
	totalEvaded: number,
	missionDay: number,
	missionRoll: number,
	missions: { MissionSave },
	-- Marca de tiempo (os.time) usada para la ganancia offline.
	lastSeenAt: number,
}

-- Un paso lleva los datos de la versión N a la N+1. Nunca editar uno ya publicado.
export type MigrationStep = (data: { [string]: any }) -> ()

local ProfileSchema = {}

ProfileSchema.currentVersion = 1

-- Índice = versión de origen + 1 (el primero migra de 0 a 1).
ProfileSchema.steps = {
	function(data)
		data.cash = data.cash or 0
		data.cars = data.cars or { sunny = { upgrades = {} } }
		data.equippedCar = data.equippedCar or "sunny"
		data.zones = data.zones or { beach = true }
		data.selectedZone = data.selectedZone or "beach"
	end,
} :: { MigrationStep }

function ProfileSchema.default(): ProfileData
	return {
		version = ProfileSchema.currentVersion,
		cash = 0,
		tokens = 0,
		rebirths = 0,
		rebirthTree = {},
		cars = { sunny = { upgrades = {} } },
		equippedCar = "sunny",
		zones = { beach = true },
		selectedZone = "beach",
		cosmetics = {},
		equipped = {},
		receipts = {},
		starterPackBought = false,
		continues = 0,
		boostSeconds = 0,
		bestSeconds = 0,
		bestUsedContinue = false,
		totalRuns = 0,
		totalEvaded = 0,
		missionDay = 0,
		missionRoll = 0,
		missions = {},
		lastSeenAt = 0,
	}
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

--[[
	Devuelve una copia migrada. Si no se puede migrar devuelve nil y el motivo:
	los datos originales quedan intactos y no deben sobrescribirse.
]]
function ProfileSchema.migrate(
	raw: unknown,
	steps: { MigrationStep }?,
	targetVersion: number?
): ({ [string]: any }?, string?)
	if type(raw) ~= "table" then
		return nil, "profile data is not a table"
	end
	local migrationSteps = steps or ProfileSchema.steps
	local target = targetVersion or ProfileSchema.currentVersion
	local data = deepCopy(raw)
	local version = data.version or 0
	if type(version) ~= "number" or version % 1 ~= 0 or version < 0 then
		return nil, "invalid schema version"
	end
	if version > target then
		return nil, "profile was saved by a newer version of the game"
	end
	for from = version, target - 1 do
		local step = migrationSteps[from + 1]
		if not step then
			return nil, `missing migration from version {from}`
		end
		local ok, message = pcall(step :: any, data)
		if not ok then
			return nil, `migration from version {from} failed: {message}`
		end
		data.version = from + 1
	end
	return data, nil
end

local function count(value: unknown): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 0
	end
	return math.floor(value)
end

local function levels(value: unknown): { [string]: number }
	local result: { [string]: number } = {}
	if type(value) == "table" then
		for key, level in value :: { [unknown]: unknown } do
			if type(key) == "string" then
				result[key] = count(level)
			end
		end
	end
	return result
end

local function flags(value: unknown): { [string]: boolean }
	local result: { [string]: boolean } = {}
	if type(value) == "table" then
		for key, flag in value :: { [unknown]: unknown } do
			if type(key) == "string" and flag == true then
				result[key] = true
			end
		end
	end
	return result
end

local function strings(value: unknown): { string }
	local result: { string } = {}
	if type(value) == "table" then
		for _, item in value :: { unknown } do
			if type(item) == "string" then
				table.insert(result, item)
			end
		end
	end
	return result
end

local function cars(value: unknown): { [string]: CarSave }
	local result: { [string]: CarSave } = {}
	if type(value) == "table" then
		for key, car in value :: { [unknown]: unknown } do
			if type(key) == "string" and type(car) == "table" then
				result[key] = { upgrades = levels((car :: any).upgrades) }
			end
		end
	end
	if not result.sunny then
		result.sunny = { upgrades = {} }
	end
	return result
end

local function equipped(value: unknown): { [string]: string }
	local result: { [string]: string } = {}
	if type(value) == "table" then
		for slot, id in value :: { [unknown]: unknown } do
			if type(slot) == "string" and type(id) == "string" then
				result[slot] = id
			end
		end
	end
	return result
end

local function missions(value: unknown): { MissionSave }
	local result: { MissionSave } = {}
	if type(value) == "table" then
		for _, item in value :: { unknown } do
			local mission = item :: any
			if type(mission) == "table" and type(mission.id) == "string" then
				table.insert(result, {
					id = mission.id,
					progress = count(mission.progress),
					claimed = mission.claimed == true,
				})
			end
		end
	end
	return result
end

local NUMBERS = {
	"cash",
	"tokens",
	"rebirths",
	"continues",
	"boostSeconds",
	"bestSeconds",
	"totalRuns",
	"totalEvaded",
	"missionDay",
	"missionRoll",
	"lastSeenAt",
}

-- Migra y normaliza los valores antes de usarlos en el juego.
function ProfileSchema.load(raw: unknown): (ProfileData?, string?)
	local data, problem = ProfileSchema.migrate(raw)
	if not data then
		return nil, problem
	end
	for _, key in NUMBERS do
		data[key] = count(data[key])
	end
	data.rebirthTree = levels(data.rebirthTree)
	data.cars = cars(data.cars)
	data.zones = flags(data.zones)
	data.zones.beach = true
	data.cosmetics = flags(data.cosmetics)
	data.equipped = equipped(data.equipped)
	data.receipts = strings(data.receipts)
	data.missions = missions(data.missions)
	data.starterPackBought = data.starterPackBought == true
	data.bestUsedContinue = data.bestUsedContinue == true
	if type(data.equippedCar) ~= "string" or not data.cars[data.equippedCar] then
		data.equippedCar = "sunny"
	end
	if type(data.selectedZone) ~= "string" or not data.zones[data.selectedZone] then
		data.selectedZone = "beach"
	end
	return (data :: any) :: ProfileData, nil
end

return ProfileSchema
