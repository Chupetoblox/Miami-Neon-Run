--!strict
-- Única declaración de remotes. El server los crea; el cliente los espera.

local RateLimiter = require("../logic/RateLimiter")

export type Definition = {
	name: string,
	className: "RemoteEvent" | "UnreliableRemoteEvent",
	-- Obligatorio en los remotes que escucha el server.
	limit: RateLimiter.Limit?,
}

local all: { Definition } = {}

local function define(definition: Definition): Definition
	table.insert(all, definition)
	return definition
end

local function toServer(name: string, burst: number, perSecond: number): Definition
	return define({
		name = name,
		className = "RemoteEvent",
		limit = { burst = burst, perSecond = perSecond },
	})
end

local function toClient(name: string): Definition
	return define({ name = name, className = "RemoteEvent" })
end

local Remotes = {
	folderName = "Remotes",
	all = all,

	-- Cliente -> server.
	clientReady = toServer("ClientReady", 3, 0.5),
	startRun = toServer("StartRun", 3, 1),
	quitRun = toServer("QuitRun", 2, 0.5),
	-- Posición del auto: se pierde sin problema, la siguiente la corrige.
	report = define({
		name = "Report",
		className = "UnreliableRemoteEvent",
		limit = { burst = 30, perSecond = 30 },
	}),
	continueRun = toServer("ContinueRun", 4, 1),
	declineContinue = toServer("DeclineContinue", 3, 1),
	buyUpgrade = toServer("BuyUpgrade", 8, 6),
	buyCar = toServer("BuyCar", 4, 2),
	equipCar = toServer("EquipCar", 6, 3),
	buyZone = toServer("BuyZone", 4, 2),
	selectZone = toServer("SelectZone", 6, 3),
	buyCosmetic = toServer("BuyCosmetic", 4, 2),
	toggleCosmetic = toServer("ToggleCosmetic", 6, 3),
	rebirth = toServer("Rebirth", 2, 0.5),
	buyNode = toServer("BuyNode", 6, 3),
	claimMission = toServer("ClaimMission", 4, 2),
	-- Pedir que Roblox muestre la ventana de compra.
	purchase = toServer("Purchase", 3, 1),

	-- Server -> cliente.
	profile = toClient("Profile"),
	runStarted = toClient("RunStarted"),
	runState = toClient("RunState"),
	runEvents = toClient("RunEvents"),
	runDown = toClient("RunDown"),
	runRevived = toClient("RunRevived"),
	runEnded = toClient("RunEnded"),
	cityEvent = toClient("CityEvent"),
	leaderboard = toClient("Leaderboard"),
	offer = toClient("Offer"),
	notice = toClient("Notice"),
	snapshot = define({ name = "Snapshot", className = "UnreliableRemoteEvent" }),
}

return Remotes
