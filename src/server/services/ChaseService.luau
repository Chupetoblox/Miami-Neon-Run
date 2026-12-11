--!strict
-- Ciclo de vida de las runs: arranca, simula, ofrece Continue y paga al terminar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Monetization = require(Shared.config.Monetization)
local PoliceConfig = require(Shared.config.Police)
local RunConfig = require(Shared.config.Run)
local Zones = require(Shared.config.Zones)
local CityLayout = require(Shared.logic.CityLayout)
local Economy = require(Shared.logic.Economy)
local Missions = require(Shared.logic.Missions)
local PoliceSim = require(Shared.logic.PoliceSim)
local ProfileSchema = require(Shared.logic.ProfileSchema)
local RunSim = require(Shared.logic.RunSim)
local Snapshot = require(Shared.logic.Snapshot)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local ServerNet = require(script.Parent.Parent.net.ServerNet)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local PassService = require(script.Parent.PassService)
local ProfileService = require(script.Parent.ProfileService)
local StoreService = require(script.Parent.StoreService)

local STEP = 1 / 20
local BOOST_MULTIPLIER = 2
-- Tiempo para completar la ventana de compra del Continue.
local PURCHASE_SECONDS = 60

type Session = {
	run: RunSim.Run,
	zoneId: string,
	-- Instante límite para decidir el Continue (nil mientras corre).
	deadline: number?,
	buying: boolean,
	stateTimer: number,
	snapshotTimer: number,
}

local ChaseService = {}

ChaseService.name = "ChaseService"

local sessions: { [Player]: Session } = {}
local layouts: { [string]: CityLayout.Layout } = {}
local random = Random.new()

local function layoutFor(zoneId: string): CityLayout.Layout
	local layout = layouts[zoneId]
	if not layout then
		layout = CityLayout.generate(zoneId)
		layouts[zoneId] = layout
	end
	return layout :: CityLayout.Layout
end

-- El avatar espera quieto en el garage mientras su dueño maneja.
local function park(player: Player, parked: boolean)
	player:SetAttribute("InRun", parked)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = parked
	end
end

local function start(player: Player)
	local data = DataService.get(player)
	local current = sessions[player]
	if not data or current then
		return
	end
	local zone = Zones.get(data.selectedZone)
		or assert(Zones.get(Zones.starterId), "no starter zone")
	local stats = Economy.stats(data, data.equippedCar, PassService.perks(player))
	local event = EventService.current()
	local multiplier = zone.cashMultiplier
		* event.cashMultiplier
		* (if data.boostSeconds > 0 then BOOST_MULTIPLIER else 1)
	local run =
		RunSim.new(layoutFor(zone.id), stats, multiplier, random:NextInteger(1, 1e6), os.clock())
	sessions[player] = {
		run = run,
		zoneId = zone.id,
		deadline = nil,
		buying = false,
		stateTimer = 0,
		snapshotTimer = 0,
	}
	park(player, true)
	local payload: Payloads.RunStarted = {
		zoneId = zone.id,
		carId = data.equippedCar,
		stats = stats,
		eventId = event.id,
	}
	ServerNet.send(Remotes.runStarted, player, payload)
end

local function sendState(player: Player, run: RunSim.Run)
	local state: Payloads.RunState = {
		seconds = run.seconds,
		cops = run.police.launched,
		health = run.health,
		maxHealth = run.stats.armor,
		cash = math.floor(run.cash),
		combo = run.combo,
		multiplier = RunSim.comboMultiplier(run.combo),
		busted = math.clamp(run.bustedTimer / PoliceConfig.bustedSeconds, 0, 1),
		helicopter = PoliceSim.helicopter(run.police),
		pickups = run.pickups,
		spikes = run.police.spikes,
	}
	ServerNet.send(Remotes.runState, player, state)
end

local function recordRun(data: ProfileSchema.ProfileData, session: Session): Payloads.RunEnded
	local run = session.run
	local cheated = run.reason == "cheat"
	local seconds = if cheated then 0 else math.floor(run.seconds)
	local earned = if cheated then 0 else math.floor(run.cash)
	local newRecord = seconds > data.bestSeconds
	if newRecord then
		data.bestSeconds = seconds
		data.bestUsedContinue = run.usedContinue
	end
	data.cash += earned
	data.totalRuns += 1
	data.totalEvaded += run.police.evaded + run.nearMisses
	data.boostSeconds = math.max(0, data.boostSeconds - math.floor(run.seconds))
	Missions.applyRun(data, {
		seconds = seconds,
		cash = earned,
		nearMisses = run.nearMisses,
		drift = run.driftSeconds,
		jumps = run.jumps,
	})
	return {
		reason = run.reason or "quit",
		zoneId = session.zoneId,
		seconds = seconds,
		cops = run.police.launched,
		evaded = run.police.evaded + run.nearMisses,
		cash = earned,
		best = data.bestSeconds,
		newRecord = newRecord and seconds > 0,
		nearMisses = run.nearMisses,
		jumps = run.jumps,
		unlockedCars = Economy.unlockSecrets(data, session.zoneId, seconds),
	}
end

-- Ofertas en momentos naturales, nunca antes de terminar la primera run.
local function offerAfter(
	player: Player,
	data: ProfileSchema.ProfileData,
	summary: Payloads.RunEnded
)
	if not PassService.offersAllowed(player) then
		return
	end
	if data.totalRuns == 1 and not data.starterPackBought then
		ServerNet.send(Remotes.offer, player, { kind = "starterPack" })
	elseif summary.newRecord and data.totalRuns % 3 == 0 then
		ServerNet.send(Remotes.offer, player, { kind = "record" })
	end
end

local function finish(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	park(player, false)
	local data = DataService.get(player)
	if not data then
		return
	end
	local summary = recordRun(data, session)
	ProfileService.publish(player)
	ServerNet.send(Remotes.runEnded, player, summary)
	if summary.seconds > 0 then
		LeaderboardService.submit(player, data.bestSeconds, data.bestUsedContinue)
	end
	offerAfter(player, data, summary)
end

local function offerContinue(player: Player, session: Session)
	local data = DataService.get(player)
	local run = session.run
	if not data or run.usedContinue then
		finish(player)
		return
	end
	session.deadline = os.clock() + RunConfig.continueWindowSeconds
	local seconds = math.floor(run.seconds)
	local gap = data.bestSeconds - seconds
	local nearRecord = data.bestSeconds > 0 and gap >= 0 and seconds >= data.bestSeconds * 0.7
	local payload: Payloads.RunDown = {
		reason = run.reason or "wrecked",
		seconds = seconds,
		canContinue = true,
		productKey = Monetization.continueProduct(seconds),
		owned = data.continues,
		window = RunConfig.continueWindowSeconds,
		recordGap = if nearRecord then gap else nil,
	}
	sendState(player, run)
	ServerNet.send(Remotes.runDown, player, payload)
end

local function revive(player: Player)
	local session = sessions[player]
	local data = DataService.get(player)
	if not session or not data or data.continues <= 0 then
		return
	end
	if RunSim.revive(session.run, os.clock()) then
		data.continues -= 1
		session.deadline = nil
		session.buying = false
		ProfileService.publish(player)
		ServerNet.send(Remotes.runRevived, player, true)
	end
end

local function requestContinue(player: Player)
	local session = sessions[player]
	local data = DataService.get(player)
	if not session or not data or session.run.status ~= "down" then
		return
	end
	if data.continues > 0 then
		revive(player)
	elseif not session.buying then
		session.buying = true
		session.deadline = os.clock() + PURCHASE_SECONDS
		StoreService.prompt(player, {
			kind = "product",
			key = Monetization.continueProduct(math.floor(session.run.seconds)),
		})
	end
end

local function advance(player: Player, session: Session, dt: number)
	local run = session.run
	if run.status == "down" then
		if session.deadline and os.clock() > session.deadline then
			finish(player)
		end
		return
	end
	local events = RunSim.step(run, dt, os.clock())
	if #events > 0 then
		ServerNet.send(Remotes.runEvents, player, events)
	end
	-- El paso pudo cambiar el estado, así que se vuelve a leer sin el tipo acotado.
	local status = run.status :: string
	if status == "over" then
		finish(player)
		return
	end
	if status == "down" then
		offerContinue(player, session)
		return
	end
	session.snapshotTimer += dt
	if session.snapshotTimer >= 1 / RunConfig.snapshotRate then
		session.snapshotTimer = 0
		for _, packet in Snapshot.encode(run.police.cops :: { any }) do
			ServerNet.send(Remotes.snapshot, player, packet)
		end
	end
	session.stateTimer += dt
	if session.stateTimer >= 1 / RunConfig.stateRate then
		session.stateTimer = 0
		sendState(player, run)
	end
end

function ChaseService.init()
	ServerNet.listen(Remotes.startRun, Payloads.parseEmpty, start)
	ServerNet.listen(Remotes.report, Payloads.parseReport, function(player, report)
		local session = sessions[player]
		if session then
			RunSim.report(session.run, report, os.clock())
		end
	end)
	ServerNet.listen(Remotes.quitRun, Payloads.parseEmpty, function(player)
		finish(player)
	end)
	ServerNet.listen(Remotes.continueRun, Payloads.parseEmpty, requestContinue)
	ServerNet.listen(Remotes.declineContinue, Payloads.parseEmpty, function(player)
		local session = sessions[player]
		if session and session.run.status == "down" then
			finish(player)
		end
	end)
	StoreService.granted.connect(function(player)
		local session = sessions[player]
		if session and session.buying then
			revive(player)
		end
	end)
	StoreService.cancelled.connect(function(player)
		local session = sessions[player]
		if session and session.buying then
			finish(player)
		end
	end)
	-- Si se va en medio de una run, cobra lo que juntó.
	DataService.releasing.connect(function(player)
		finish(player)
		sessions[player] = nil
	end)
end

function ChaseService.start()
	local pending = 0
	RunService.Heartbeat:Connect(function(delta)
		pending = math.min(pending + delta, 0.25)
		while pending >= STEP do
			pending -= STEP
			for player, session in sessions do
				if player.Parent == Players then
					advance(player, session, STEP)
				end
			end
		end
	end)
end

return ChaseService
