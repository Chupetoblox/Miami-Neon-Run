--!strict
-- El garage social: se construye una vez y muestra los autos y récords de todos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared.art.CarBuilder)
local Parts = require(Shared.art.Parts)
local Props = require(Shared.art.Props)
local Cars = require(Shared.config.Cars)
local Hub = require(Shared.config.Hub)
local Payloads = require(Shared.net.Payloads)
local Format = require(Shared.util.Format)
local DataService = require(script.Parent.DataService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local PassService = require(script.Parent.PassService)
local ProfileService = require(script.Parent.ProfileService)

local PINK = Color3.fromRGB(255, 60, 160)
local CYAN = Color3.fromRGB(70, 230, 255)
local VIOLET = Color3.fromRGB(150, 80, 255)
local GOLD = Color3.fromRGB(255, 196, 60)

type Display = { slot: number, folder: Folder, signature: string }

local GarageService = {}

GarageService.name = "GarageService"

local displays: { [Player]: Display } = {}
local hubFolder: Folder
local boards: { [string]: TextLabel } = {}

local function floor(parent: Instance)
	local width, depth = Hub.floorSize[1], Hub.floorSize[2]
	Parts.block(parent, {
		size = Vector3.new(width, 4, depth),
		cframe = CFrame.new(0, -2, 0),
		color = Color3.fromRGB(34, 24, 56),
		reflectance = 0.12,
		collide = true,
		name = "Floor",
	})
	for x = -width / 2, width / 2, 24 do
		Parts.block(parent, {
			size = Vector3.new(0.25, 0.1, depth),
			cframe = CFrame.new(x, 0.02, 0),
			color = VIOLET,
			material = Enum.Material.Neon,
			transparency = 0.55,
		})
	end
	for z = -depth / 2, depth / 2, 24 do
		Parts.block(parent, {
			size = Vector3.new(width, 0.1, 0.25),
			cframe = CFrame.new(0, 0.02, z),
			color = VIOLET,
			material = Enum.Material.Neon,
			transparency = 0.55,
		})
	end
	-- Borde que brilla y paredes invisibles para no caerse.
	for _, side in
		{
			{ Vector3.new(width, 1, 1), Vector3.new(0, 0.5, depth / 2) },
			{ Vector3.new(width, 1, 1), Vector3.new(0, 0.5, -depth / 2) },
			{ Vector3.new(1, 1, depth), Vector3.new(width / 2, 0.5, 0) },
			{ Vector3.new(1, 1, depth), Vector3.new(-width / 2, 0.5, 0) },
		}
	do
		Parts.neon(parent, side[1], CFrame.new(side[2]), PINK)
		Parts.block(parent, {
			size = Vector3.new(side[1].X, 30, side[1].Z),
			cframe = CFrame.new(side[2] + Vector3.new(0, 15, 0)),
			color = PINK,
			transparency = 1,
			collide = true,
		})
	end
end

local function backdrop(parent: Instance)
	local random = Random.new(7)
	Parts.block(parent, {
		size = Vector3.new(1600, 2, 1600),
		cframe = CFrame.new(0, -9, 0),
		color = Color3.fromRGB(30, 20, 70),
		reflectance = 0.35,
		name = "Ocean",
	})
	for index = 1, 44 do
		local angle = index / 44 * math.pi * 2
		local radius = random:NextNumber(260, 380)
		local height = random:NextNumber(30, 130)
		local at = CFrame.new(math.cos(angle) * radius, height / 2 - 8, math.sin(angle) * radius)
		-- Deja libre el horizonte del atardecer, al frente.
		if math.sin(angle) > -0.75 then
			local width = random:NextNumber(24, 48)
			Parts.block(parent, {
				size = Vector3.new(width, height, width),
				cframe = at,
				color = Color3.fromRGB(32, 20, 62),
			})
			local trim = ({ PINK, CYAN, VIOLET })[index % 3 + 1]
			Parts.neon(
				parent,
				Vector3.new(width + 1, 1, width + 1),
				at * CFrame.new(0, height / 2, 0),
				trim
			)
			for band = 1, 3 do
				Parts.block(parent, {
					size = Vector3.new(width + 0.4, 1.2, width + 0.4),
					cframe = at * CFrame.new(0, height * (band / 4 - 0.4), 0),
					color = trim,
					material = Enum.Material.Neon,
					transparency = 0.45,
				})
			end
		end
	end
	for index = 0, 13 do
		local side = if index % 2 == 0 then -1 else 1
		local z = 80 - (index // 2) * 27
		Props.palm(
			parent,
			Vector3.new(side * 112, 0, z),
			20 + index % 3 * 3,
			index,
			if index % 4 < 2 then PINK else CYAN
		)
	end
	for x = -75, 75, 50 do
		Props.lamp(parent, Vector3.new(x, 0, -66), CYAN, true)
	end
end

local function board(parent: Instance, key: string, title: string, x: number, color: Color3)
	local at = CFrame.new(x, 22, -86) * CFrame.Angles(0, math.rad(if x < 0 then 14 else -14), 0)
	local panel = Parts.block(parent, {
		size = Vector3.new(34, 30, 1),
		cframe = at,
		color = Color3.fromRGB(16, 10, 34),
		name = "Board",
	})
	for _, offset in { 15.4, -15.4 } do
		Parts.neon(parent, Vector3.new(35, 0.6, 1.2), at * CFrame.new(0, offset, 0), color)
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = panel
	local heading = Instance.new("TextLabel")
	heading.BackgroundTransparency = 1
	heading.Size = UDim2.fromScale(1, 0.18)
	heading.Font = Enum.Font.Michroma
	heading.Text = title
	heading.TextColor3 = color
	heading.TextScaled = true
	heading.Parent = gui
	local list = Instance.new("TextLabel")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromScale(0.05, 0.22)
	list.Size = UDim2.fromScale(0.9, 0.74)
	list.Font = Enum.Font.GothamBold
	list.Text = "No runs yet"
	list.TextColor3 = Color3.new(1, 1, 1)
	list.TextSize = 40
	list.TextXAlignment = Enum.TextXAlignment.Left
	list.TextYAlignment = Enum.TextYAlignment.Top
	list.Parent = gui
	boards[key] = list
end

local function station(parent: Instance, info: typeof(Hub.stations[1]))
	local color = Parts.rgb(info.color)
	local at = Vector3.new(info.position[1], info.position[2], info.position[3])
	local pad = Parts.block(parent, {
		size = Vector3.new(0.4, 13, 13),
		cframe = CFrame.new(at + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = color,
		material = Enum.Material.Neon,
		transparency = 0.45,
		shape = Enum.PartType.Cylinder,
		name = info.id,
	})
	Parts.light(pad, color, 18, 1.5)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(12, 3)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 160
	gui.Parent = pad
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Michroma
	label.Text = info.label
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeColor3 = color
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.Parent = gui
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = info.label
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Station", info.id)
	prompt.Parent = pad
end

local function build()
	hubFolder = Instance.new("Folder")
	hubFolder.Name = "Garage"
	floor(hubFolder)
	backdrop(hubFolder)
	Parts.sign(
		hubFolder,
		Vector3.new(56, 11, 1),
		CFrame.new(0, 44, -92),
		"PALM SHORES GARAGE",
		PINK
	)
	board(hubFolder, "server", "SERVER TOP", -48, CYAN)
	board(hubFolder, "global", "WORLD TOP", 48, GOLD)
	for _, info in Hub.stations do
		station(hubFolder, info)
	end
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Size = Vector3.new(14, 1, 10)
	spawnPad.Position = Vector3.new(Hub.spawn[1], 0, Hub.spawn[3])
	spawnPad.Anchored = true
	spawnPad.Transparency = 1
	spawnPad.Neutral = true
	-- Sin la burbuja de protección al aparecer.
	spawnPad.Duration = 0
	spawnPad.Parent = hubFolder
	local decal = spawnPad:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	hubFolder.Parent = Workspace
end

local function pedestal(parent: Instance, position: Vector3, color: Color3, height: number)
	Parts.block(parent, {
		size = Vector3.new(height, 17, 17),
		cframe = CFrame.new(position + Vector3.new(0, height / 2, 0))
			* CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(24, 16, 44),
		shape = Enum.PartType.Cylinder,
		reflectance = 0.2,
		collide = true,
	})
	Parts.block(parent, {
		size = Vector3.new(0.2, 17.6, 17.6),
		cframe = CFrame.new(position + Vector3.new(0, height - 0.3, 0))
			* CFrame.Angles(0, 0, math.pi / 2),
		color = color,
		material = Enum.Material.Neon,
		transparency = 0.5,
		shape = Enum.PartType.Cylinder,
	})
end

local function placeCar(
	parent: Instance,
	carId: string,
	look: CarBuilder.Look,
	position: Vector3,
	tag: string
)
	local model = CarBuilder.build(carId, look)
	local height = 1.2
	local facing = CFrame.lookAt(position, Vector3.new(0, position.Y, 60))
	model:PivotTo(facing + Vector3.new(0, height, 0))
	model.Parent = parent
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(13, 3.2)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 130
	gui.Parent = model.PrimaryPart
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.Text = tag
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.TextScaled = true
	label.Parent = gui
end

-- El mejor auto que no esté equipado, para la plataforma VIP.
local function secondCar(owned: { [string]: any }, equipped: string): string
	local best = equipped
	for _, car in Cars.list do
		if owned[car.id] and car.id ~= equipped then
			best = car.id
		end
	end
	return best
end

local function refresh(player: Player)
	local data = DataService.get(player)
	local display = displays[player]
	if not data or not display then
		return
	end
	local vip = PassService.perks(player).vipGarage
	local look: CarBuilder.Look = {
		skin = data.equipped.skin,
		underglow = data.equipped.underglow,
		trail = nil,
	}
	local signature = `{data.equippedCar}|{look.skin}|{look.underglow}|{data.bestSeconds}|{vip}`
	if signature == display.signature then
		return
	end
	display.signature = signature
	display.folder:ClearAllChildren()
	local spot = Hub.spots[display.slot]
	local position = Vector3.new(spot[1], 0, spot[2])
	pedestal(display.folder, position, if vip then GOLD else CYAN, 1.2)
	local name = if vip then `★ {player.DisplayName}` else player.DisplayName
	placeCar(
		display.folder,
		data.equippedCar,
		look,
		position,
		`{name}\nBest {Format.clock(data.bestSeconds)}`
	)
	if vip then
		local gold = Hub.vipSpots[display.slot]
		local vipPosition = Vector3.new(gold[1], 0, gold[2])
		pedestal(display.folder, vipPosition, GOLD, 1.2)
		placeCar(
			display.folder,
			secondCar(data.cars, data.equippedCar),
			look,
			vipPosition,
			`VIP · {player.DisplayName}`
		)
	end
end

local function freeSlot(): number?
	local taken: { [number]: boolean } = {}
	for _, display in displays do
		taken[display.slot] = true
	end
	for slot = 1, #Hub.spots do
		if not taken[slot] then
			return slot
		end
	end
	return nil
end

local function onProfileChanged(player: Player)
	if not displays[player] then
		local slot = freeSlot()
		if not slot then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = `Spot{slot}`
		folder.Parent = hubFolder
		displays[player] = { slot = slot, folder = folder, signature = "" }
	end
	refresh(player)
end

local function rows(entries: { Payloads.LeaderboardRow }): string
	local lines = {}
	for index, row in entries do
		if index > 10 then
			break
		end
		local mark = if row.continued then "  (continued)" else ""
		table.insert(lines, `{index}.  {row.name}   {Format.clock(row.seconds)}{mark}`)
	end
	return if #lines > 0 then table.concat(lines, "\n") else "No runs yet"
end

function GarageService.init()
	build()
	ProfileService.changed.connect(onProfileChanged)
	LeaderboardService.updated.connect(function(leaderboard)
		boards.server.Text = rows(leaderboard.server)
		boards.global.Text = rows(leaderboard.global)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local display = displays[player]
		if display then
			display.folder:Destroy()
			displays[player] = nil
		end
	end)
end

return GarageService
