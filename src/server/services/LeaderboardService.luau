--!strict
--[[
	Ranking del server y global por segundos sobrevividos. El valor guardado es
	segundos * 2 + 1 si fue sin Continue, así el ranking puede mostrar la diferencia
	y a igualdad gana la run limpia.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Signal = require(Shared.util.Signal)
local ServerNet = require(script.Parent.Parent.net.ServerNet)
local DataService = require(script.Parent.DataService)
local ProfileService = require(script.Parent.ProfileService)

local STORE_NAME = if RunService:IsStudio() then "SurvivalSecondsStudio" else "SurvivalSeconds"
local REFRESH_SECONDS = 90
local TOP_SIZE = 10

local LeaderboardService = {}

LeaderboardService.name = "LeaderboardService"
LeaderboardService.updated = Signal.new() :: Signal.Signal<Payloads.Leaderboard>

local global: { Payloads.LeaderboardRow } = {}
local names: { [number]: string } = {}
local store: OrderedDataStore? = nil

local function serverRows(): { Payloads.LeaderboardRow }
	local rows: { Payloads.LeaderboardRow } = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			table.insert(rows, {
				name = player.DisplayName,
				seconds = data.bestSeconds,
				continued = data.bestUsedContinue,
			})
		end
	end
	table.sort(rows, function(a, b)
		return a.seconds > b.seconds
	end)
	return rows
end

local function broadcast()
	local board: Payloads.Leaderboard = { server = serverRows(), global = global }
	ServerNet.broadcast(Remotes.leaderboard, board)
	LeaderboardService.updated.fire(board)
end

local function nameOf(userId: number): string
	if not names[userId] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		names[userId] = if ok then name else "Runner"
	end
	return names[userId]
end

local function readGlobal()
	local ordered = store
	if not ordered then
		return
	end
	local ok, result = pcall(function()
		return ordered:GetSortedAsync(false, TOP_SIZE):GetCurrentPage()
	end)
	if not ok then
		return
	end
	local rows: { Payloads.LeaderboardRow } = {}
	for _, entry in result :: { { key: string, value: number } } do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(rows, {
				name = nameOf(userId),
				seconds = entry.value // 2,
				continued = entry.value % 2 == 0,
			})
		end
	end
	global = rows
end

function LeaderboardService.submit(player: Player, seconds: number, continued: boolean)
	local ordered = store
	if ordered and player.UserId > 0 then
		local value = math.floor(seconds) * 2 + (if continued then 0 else 1)
		task.spawn(function()
			local ok, problem = pcall(function()
				ordered:UpdateAsync(tostring(player.UserId), function(old: number?)
					return math.max(old or 0, value)
				end)
			end)
			if not ok then
				warn(`[LeaderboardService] could not save a score: {problem}`)
			end
		end)
	end
	broadcast()
end

function LeaderboardService.start()
	-- Un lugar sin publicar no tiene DataStores.
	if game.PlaceId ~= 0 then
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore(STORE_NAME)
		end)
		store = if ok then result else nil
	end
	ProfileService.changed.connect(broadcast)
	Players.PlayerRemoving:Connect(function()
		task.defer(broadcast)
	end)
	task.spawn(function()
		while true do
			readGlobal()
			broadcast()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return LeaderboardService
