--!strict
--[[
	Passes y políticas de cada jugador, consultados a Roblox. Los passes no se guardan.
	En Studio un pase "comprado" de prueba queda solo durante la sesión.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Monetization = require(Shared.config.Monetization)
local Perks = require(Shared.logic.Perks)

local PassService = {}

PassService.name = "PassService"

local owned: { [Player]: { [string]: boolean } } = {}
local studioOwned: { [Player]: { [string]: boolean } } = {}
local offersAllowed: { [Player]: boolean } = {}

local function ownsPass(player: Player, pass: Monetization.Pass): boolean
	if pass.id <= 0 then
		return false
	end
	local ok, result = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
	end)
	return ok and result
end

-- Espera la respuesta de Roblox: no llamar desde la simulación.
function PassService.refresh(player: Player)
	local result: { [string]: boolean } = {}
	local simulated = studioOwned[player] or {}
	for _, pass in Monetization.passes do
		if ownsPass(player, pass) or simulated[pass.key] then
			result[pass.key] = true
		end
	end
	owned[player] = result
end

-- Si la consulta falla no se muestran ofertas emergentes.
function PassService.loadPolicy(player: Player)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	offersAllowed[player] = ok and not (info :: any).IsSubjectToChinaPolicies
end

function PassService.grantStudio(player: Player, key: string)
	local set = studioOwned[player] or {}
	set[key] = true
	studioOwned[player] = set
	PassService.refresh(player)
end

function PassService.owned(player: Player): { [string]: boolean }
	return owned[player] or {}
end

function PassService.perks(player: Player): Perks.Perks
	return Perks.from(PassService.owned(player))
end

function PassService.offersAllowed(player: Player): boolean
	return offersAllowed[player] == true
end

function PassService.init()
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
		studioOwned[player] = nil
		offersAllowed[player] = nil
	end)
end

return PassService
