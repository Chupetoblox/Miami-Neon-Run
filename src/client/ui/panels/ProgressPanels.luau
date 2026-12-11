--!strict
-- Misiones diarias, rebirth y rankings.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MissionConfig = require(Shared.config.Missions)
local Monetization = require(Shared.config.Monetization)
local RebirthConfig = require(Shared.config.Rebirth)
local Economy = require(Shared.logic.Economy)
local Missions = require(Shared.logic.Missions)
local Rebirth = require(Shared.logic.Rebirth)
local Payloads = require(Shared.net.Payloads)
local Remotes = require(Shared.net.Remotes)
local Format = require(Shared.util.Format)
local Theme = require(script.Parent.Parent.Theme)
local Widgets = require(script.Parent.Parent.Widgets)
local Modal = require(script.Parent.Parent.Modal)
local Actions = require(script.Parent.Actions)
local ShopPanel = require(script.Parent.ShopPanel)

local ProgressPanels = {}

local function missions(list: ScrollingFrame, profile: Payloads.Profile)
	for order, mission in profile.data.missions do
		local template = MissionConfig.get(mission.id)
		if template then
			local reward = Format.cash(Missions.reward(profile.data, mission.id))
			local row = Widgets.row(
				list,
				order,
				template.text,
				`{mission.progress} / {template.goal} · Reward {reward}`,
				Theme.cyan
			)
			if mission.claimed then
				Widgets.rowButton(row, "DONE", Theme.violet, nil)
			elseif mission.progress >= template.goal then
				Widgets.rowButton(row, "CLAIM", Theme.green:Lerp(Theme.ink, 0.2), function()
					Actions.send(Remotes.claimMission, mission.id)
				end)
			else
				Widgets.rowButton(row, "IN PROGRESS", Theme.row:Lerp(Theme.ink, 0.2), nil)
			end
		end
	end
	local skip = assert(Monetization.product("skipMissions"), "missing skip product")
	local row =
		Widgets.row(list, 10, "New missions every day", "Or get a fresh set right now.", Theme.gold)
	Widgets.rowButton(
		row,
		ShopPanel.price(skip.price),
		Theme.green:Lerp(Theme.ink, 0.25),
		function()
			Actions.buy("product", skip.key)
		end
	)
end

local function rebirth(list: ScrollingFrame, profile: Payloads.Profile)
	local data = profile.data
	local requirement = Rebirth.requirement(data.rebirths)
	local nextMultiplier = (data.rebirths + 1) * RebirthConfig.multiplierPerRebirth + 1
	local row = Widgets.row(
		list,
		1,
		`Rebirth {data.rebirths + 1}`,
		`Resets cash and upgrades. Cash x{nextMultiplier} forever, +{Rebirth.tokensFor(
			data.rebirths
		)} tokens.`,
		Theme.pink
	)
	if data.cash >= requirement then
		Widgets.rowButton(row, "REBIRTH!", Theme.pink, function()
			Actions.send(Remotes.rebirth)
		end)
	else
		Widgets.rowButton(
			row,
			`Need {Format.cash(requirement)}`,
			Theme.row:Lerp(Theme.ink, 0.2),
			nil
		)
	end
	local holder = Widgets.frame(list, { size = UDim2.new(1, 0, 0, 24), order = 2 })
	local _, progress = Widgets.bar(holder, { size = UDim2.fromScale(1, 1) }, Theme.pink)
	progress(data.cash / requirement)
	local status = `Tokens: {data.tokens}   ·   Permanent cash x{string.format(
		"%.1f",
		Economy.rebirthMultiplier(data)
	)}`
	Widgets.text(
		list,
		{ size = UDim2.new(1, 0, 0, 32), order = 3 },
		status,
		20,
		{ color = Theme.gold, font = Theme.number }
	)
	for index, node in RebirthConfig.tree do
		local level = data.rebirthTree[node.id] or 0
		local entry = Widgets.row(
			list,
			3 + index,
			`{node.name}  Lv {level}/{node.maxLevel}`,
			`{node.description} per level · kept forever`,
			Theme.violet
		)
		local cost = Rebirth.nodeCost(node.id, level)
		if cost then
			Widgets.rowButton(
				entry,
				`{cost} tokens`,
				if data.tokens >= cost
					then Theme.gold:Lerp(Theme.ink, 0.3)
					else Theme.row:Lerp(Theme.ink, 0.2),
				function()
					Actions.send(Remotes.buyNode, node.id)
				end
			)
		else
			Widgets.rowButton(entry, "MAXED", Theme.violet, nil)
		end
	end
end

local function board(rows: () -> { Payloads.LeaderboardRow }): (ScrollingFrame) -> ()
	return function(list)
		local entries = rows()
		if #entries == 0 then
			Widgets.row(list, 1, "No runs yet", "Be the first on the board.", Theme.cyan)
		end
		for index, entry in entries do
			local detail = if entry.continued then "Used a Continue" else "Clean run"
			local row = Widgets.row(
				list,
				index,
				`{index}. {entry.name}`,
				detail,
				if index == 1 then Theme.gold else Theme.cyan
			)
			Widgets.rowButton(row, Format.clock(entry.seconds), Theme.violet, nil)
		end
	end
end

local function with(
	profile: () -> Payloads.Profile?,
	render: (ScrollingFrame, Payloads.Profile) -> ()
): (ScrollingFrame) -> ()
	return function(list)
		local current = profile()
		if current then
			render(list, current)
		end
	end
end

function ProgressPanels.openMissions(profile: () -> Payloads.Profile?)
	Modal.open({
		title = "DAILY MISSIONS",
		tabs = { { name = "TODAY", render = with(profile, missions) } },
	})
end

function ProgressPanels.openRebirth(profile: () -> Payloads.Profile?)
	Modal.open({
		title = "REBIRTH",
		tabs = { { name = "REBIRTH", render = with(profile, rebirth) } },
	})
end

function ProgressPanels.openRanks(leaderboard: () -> Payloads.Leaderboard)
	Modal.open({
		title = "LONGEST SURVIVAL",
		tabs = {
			{
				name = "THIS SERVER",
				render = board(function()
					return leaderboard().server
				end),
			},
			{ name = "WORLD", render = board(function()
				return leaderboard().global
			end) },
		},
	})
end

return ProgressPanels
