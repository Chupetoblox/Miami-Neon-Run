--!strict
--[[
	Compras con Robux. Los productos se entregan solo por ProcessReceipt, de forma
	idempotente, y se confirman recién cuando el recibo quedó guardado.
	En Studio, un ítem sin id todavía (0) se simula por el mismo camino.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cosmetics = require(Shared.config.Cosmetics)
local Monetization = require(Shared.config.Monetization)
local Receipts = require(Shared.logic.Receipts)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Signal = require(Shared.util.Signal)
local ServerNet = require(script.Parent.Parent.net.ServerNet)
local DataService = require(script.Parent.DataService)
local PassService = require(script.Parent.PassService)
local ProfileService = require(script.Parent.ProfileService)

-- Cada tanto se vuelve a preguntar por los passes (compras hechas fuera del juego).
local PASS_REFRESH_SECONDS = 60

local StoreService = {}

StoreService.name = "StoreService"
-- Se acaba de acreditar un producto.
StoreService.granted = Signal.new() :: Signal.Signal<Player>
-- Cerró la ventana de compra sin comprar.
StoreService.cancelled = Signal.new() :: Signal.Signal<Player>

local function deliver(player: Player, purchaseId: string, purchase: Receipts.Purchase): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	local result = Receipts.apply(data, purchaseId, purchase, player.UserId, os.time())
	if result == "unknown" or not DataService.confirmReceipt(player, purchaseId) then
		return false
	end
	if result == "granted" then
		ProfileService.publish(player)
		StoreService.granted.fire(player)
	end
	return true
end

-- Si algo falla se responde NotProcessedYet y Roblox lo vuelve a intentar.
local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local purchase = Receipts.lookup(receipt.ProductId)
	if player and purchase and deliver(player, tostring(receipt.PurchaseId), purchase) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function unavailable(player: Player)
	ServerNet.send(Remotes.notice, player, { kind = "unavailable" })
	StoreService.cancelled.fire(player)
end

local function promptProduct(player: Player, id: number, purchase: Receipts.Purchase)
	if id > 0 then
		MarketplaceService:PromptProductPurchase(player, id)
	elseif RunService:IsStudio() then
		task.spawn(deliver, player, "studio-" .. HttpService:GenerateGUID(false), purchase)
	else
		unavailable(player)
	end
end

local function promptPass(player: Player, key: string)
	local pass = Monetization.pass(key)
	if not pass or PassService.owned(player)[key] then
		return
	end
	if pass.id > 0 then
		MarketplaceService:PromptGamePassPurchase(player, pass.id)
	elseif RunService:IsStudio() then
		PassService.grantStudio(player, key)
		ProfileService.publish(player)
		StoreService.granted.fire(player)
	else
		unavailable(player)
	end
end

function StoreService.prompt(player: Player, request: Payloads.PurchaseRequest)
	local data = DataService.get(player)
	if not data then
		return
	end
	if request.kind == "pass" then
		promptPass(player, request.key)
	elseif request.kind == "product" then
		local product = Monetization.product(request.key)
		if not product or (product.grant.starterPack and data.starterPackBought) then
			return
		end
		promptProduct(player, product.id, { kind = "product", key = product.key })
	else
		local cosmetic = Cosmetics.get(request.key)
		if cosmetic and cosmetic.robux and not data.cosmetics[cosmetic.id] then
			promptProduct(player, cosmetic.productId, { kind = "cosmetic", id = cosmetic.id })
		end
	end
end

local function applyPasses(player: Player)
	PassService.refresh(player)
	ProfileService.publish(player)
end

function StoreService.init()
	(MarketplaceService :: any).ProcessReceipt = processReceipt
	-- Roblox avisa la compra; la propiedad se vuelve a verificar en el server.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, _, purchased)
		if purchased then
			applyPasses(player)
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _, purchased)
		local player = Players:GetPlayerByUserId(userId)
		if player and not purchased then
			StoreService.cancelled.fire(player)
		end
	end)
	ServerNet.listen(Remotes.purchase, Payloads.parsePurchase, StoreService.prompt)
end

function StoreService.start()
	task.spawn(function()
		while true do
			task.wait(PASS_REFRESH_SECONDS)
			for _, player in Players:GetPlayers() do
				if DataService.get(player) then
					task.spawn(applyPasses, player)
				end
			end
		end
	end)
end

return StoreService
