local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local FormatNumber = require(Shared.Utilities.FormatNumber)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PlotService = require(script.Parent.PlotService)
local VaultService = require(script.Parent.VaultService)

local L = GameConfig.Leaderboard

-- Two kinds of leaderboard, both fed only from server-side data:
--   1. the built-in player list (leaderstats) for the current server, and
--   2. global top-10 boards in the corridor, backed by ordered data stores.
local LeaderboardService = {}

local BOARDS = {
	Lifetime = { Stat = "LifetimeTotalShredded", Format = FormatNumber.Money },
	Rebirths = { Stat = "Rebirths", Format = function(value: number): string
		return tostring(value)
	end },
}
local stores: { [string]: OrderedDataStore } = {}
local nameCache: { [number]: string } = {}

local function updateLeaderstats()
	for player, vault in VaultService.GetVaults() do
		local stats: any = player:FindFirstChild("leaderstats")
		if stats then
			stats.Shredded.Value = math.floor(vault.Data.LifetimeTotalShredded)
			stats.Rebirths.Value = vault.Data.Rebirths
		end
	end
end

local function nameFor(userId: number): string
	if not nameCache[userId] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		nameCache[userId] = if ok then name else "Player " .. userId
	end
	return nameCache[userId]
end

local function refreshBoard(key: string)
	local def, label, store = BOARDS[key], PlotService.Boards[key], stores[key]
	if not label then
		return
	end
	if not store then
		label.Text = "Global boards need a published place.\nIn Studio, set Data.SaveInStudio = true\nto test them."
		return
	end
	-- Write this server's players (never profiles that are not being saved), then read the top entries.
	for player, vault in VaultService.GetVaults() do
		local value = math.floor(vault.Data[def.Stat])
		if value > 0 and not PlayerDataService.IsTemporary(player) then
			local ok, err = pcall(function()
				store:SetAsync(tostring(player.UserId), value)
			end)
			if not ok then
				warn(string.format("[Leaderboard] Could not write %s for %s: %s", key, player.Name, tostring(err)))
			end
		end
	end
	local ok, result = pcall(function()
		return store:GetSortedAsync(false, L.TopCount):GetCurrentPage()
	end)
	if not ok then
		warn(string.format("[Leaderboard] Could not read %s: %s", key, tostring(result)))
		return
	end
	local lines = {}
	for rank, entry in result do
		table.insert(lines, string.format("%2d. %-20s %s", rank, nameFor(tonumber(entry.key) or 0), def.Format(entry.value)))
	end
	label.Text = if #lines > 0 then table.concat(lines, "\n") else "No entries yet."
end

function LeaderboardService.Init()
	VaultService.OnReady(function(player: Player, vault)
		if player:FindFirstChild("leaderstats") then
			return
		end
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		local shredded = Instance.new("IntValue") -- first value = the one the player list sorts by
		shredded.Name = "Shredded"
		shredded.Value = math.floor(vault.Data.LifetimeTotalShredded)
		shredded.Parent = stats
		local rebirths = Instance.new("IntValue")
		rebirths.Name = "Rebirths"
		rebirths.Value = vault.Data.Rebirths
		rebirths.Parent = stats
		stats.Parent = player
	end)
end

function LeaderboardService.Start()
	if PlayerDataService.UsesRealStore() then
		for key in BOARDS do
			local ok, result = pcall(function()
				return DataStoreService:GetOrderedDataStore(L.StorePrefix .. key)
			end)
			if ok then
				stores[key] = result
			else
				warn(string.format("[Leaderboard] No ordered store for %s: %s", key, tostring(result)))
			end
		end
	end
	task.spawn(function()
		while true do
			task.wait(2)
			updateLeaderstats()
		end
	end)
	task.spawn(function()
		while true do
			for key in BOARDS do
				local ok, err = xpcall(refreshBoard, debug.traceback, key)
				if not ok then
					warn("[Leaderboard] refresh failed:\n" .. tostring(err))
				end
			end
			task.wait(L.RefreshInterval)
		end
	end)
end

return LeaderboardService
