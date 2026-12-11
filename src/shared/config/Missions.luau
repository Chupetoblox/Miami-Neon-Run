--!strict
-- Misiones diarias. Cada día salen tres distintas.

export type Metric = "seconds" | "cash" | "nearMisses" | "drift" | "jumps" | "runs"

export type Template = {
	id: string,
	metric: Metric,
	-- "best": cuenta la mejor run. "total": se acumula entre runs.
	mode: "best" | "total",
	goal: number,
	reward: number,
	text: string,
}

local Missions = {}

Missions.perDay = 3

Missions.pool = {
	{
		id = "survive45",
		metric = "seconds",
		mode = "best",
		goal = 45,
		reward = 400,
		text = "Survive 45s in one run",
	},
	{
		id = "survive90",
		metric = "seconds",
		mode = "best",
		goal = 90,
		reward = 1000,
		text = "Survive 90s in one run",
	},
	{
		id = "cash800",
		metric = "cash",
		mode = "total",
		goal = 800,
		reward = 500,
		text = "Earn $800 on the road",
	},
	{
		id = "cash4000",
		metric = "cash",
		mode = "total",
		goal = 4000,
		reward = 1500,
		text = "Earn $4,000 on the road",
	},
	{
		id = "nearmiss10",
		metric = "nearMisses",
		mode = "total",
		goal = 10,
		reward = 600,
		text = "Pull off 10 near misses",
	},
	{
		id = "nearmiss30",
		metric = "nearMisses",
		mode = "total",
		goal = 30,
		reward = 1400,
		text = "Pull off 30 near misses",
	},
	{
		id = "drift15",
		metric = "drift",
		mode = "total",
		goal = 15,
		reward = 500,
		text = "Drift for 15 seconds",
	},
	{
		id = "jumps5",
		metric = "jumps",
		mode = "total",
		goal = 5,
		reward = 600,
		text = "Hit 5 ramp jumps",
	},
	{ id = "runs5", metric = "runs", mode = "total", goal = 5, reward = 700, text = "Play 5 runs" },
} :: { Template }

local byId: { [string]: Template } = {}
for _, template in Missions.pool do
	byId[template.id] = template
end

function Missions.get(id: string): Template?
	return byId[id]
end

return Missions
