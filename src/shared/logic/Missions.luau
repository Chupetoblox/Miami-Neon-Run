--!strict
-- Tres misiones por día, elegidas de forma determinista por jugador y fecha.

local Config = require("../config/Missions")
local ProfileSchema = require("./ProfileSchema")
local Rng = require("./Rng")

export type RunSummary = {
	seconds: number,
	cash: number,
	nearMisses: number,
	drift: number,
	jumps: number,
}

local Missions = {}

local SECONDS_PER_DAY = 86400

function Missions.dayOf(timestamp: number): number
	return math.floor(timestamp / SECONDS_PER_DAY)
end

function Missions.roll(seed: number): { ProfileSchema.MissionSave }
	local rng = Rng.new(seed)
	local pool = table.clone(Config.pool)
	local picked: { ProfileSchema.MissionSave } = {}
	local used: { [string]: boolean } = {}
	while #picked < Config.perDay and #pool > 0 do
		local template = table.remove(pool, rng.int(1, #pool)) :: Config.Template
		-- Una sola misión por métrica para que el trío sea variado.
		if not used[template.metric] then
			used[template.metric] = true
			table.insert(picked, { id = template.id, progress = 0, claimed = false })
		end
	end
	return picked
end

local function seedFor(userId: number, day: number, roll: number): number
	return (userId % 100000) * 131 + day * 17 + roll * 7919
end

-- Cambia el set si empezó un día nuevo. Devuelve true si cambió.
function Missions.refresh(data: ProfileSchema.ProfileData, userId: number, now: number): boolean
	local day = Missions.dayOf(now)
	if data.missionDay == day and #data.missions > 0 then
		return false
	end
	data.missionDay = day
	data.missionRoll = 0
	data.missions = Missions.roll(seedFor(userId, day, 0))
	return true
end

-- Producto "New Missions Now": otro set sin esperar al día siguiente.
function Missions.skip(data: ProfileSchema.ProfileData, userId: number, now: number)
	data.missionDay = Missions.dayOf(now)
	data.missionRoll += 1
	data.missions = Missions.roll(seedFor(userId, data.missionDay, data.missionRoll))
end

function Missions.applyRun(data: ProfileSchema.ProfileData, summary: RunSummary)
	local values = {
		seconds = summary.seconds,
		cash = summary.cash,
		nearMisses = summary.nearMisses,
		drift = summary.drift,
		jumps = summary.jumps,
		runs = 1,
	}
	for _, mission in data.missions do
		local template = Config.get(mission.id)
		if template then
			local value = math.floor((values :: { [string]: number })[template.metric])
			local progress = if template.mode == "best"
				then math.max(mission.progress, value)
				else mission.progress + value
			mission.progress = math.min(progress, template.goal)
		end
	end
end

function Missions.reward(data: ProfileSchema.ProfileData, missionId: string): number
	local template = Config.get(missionId)
	return if template then math.floor(template.reward * (1 + data.rebirths)) else 0
end

function Missions.claim(data: ProfileSchema.ProfileData, missionId: string): boolean
	for _, mission in data.missions do
		local template = Config.get(mission.id)
		if mission.id == missionId and template then
			if mission.claimed or mission.progress < template.goal then
				return false
			end
			mission.claimed = true
			data.cash += Missions.reward(data, missionId)
			return true
		end
	end
	return false
end

return Missions
