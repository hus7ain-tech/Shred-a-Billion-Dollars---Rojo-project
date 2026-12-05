local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local RebirthConfig = require(Shared.Config.RebirthConfig)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local PlayerDataTypes = require(Shared.Types.PlayerDataTypes)
local Validation = require(Shared.Utilities.Validation)
local Remotes = require(Shared.Remotes)

local D = GameConfig.Data
local PlayerDataService = {}

-- profile = { Data, LockId, Temporary, Saving, Released }
-- Stored value per key = { Data = PlayerData, Lock = { Id = guid, Time = os.time() } }
local profiles: { [Player]: any } = {}
local store: DataStore? = nil
local memoryStore: { [string]: any } = {} -- Studio fallback; lives only as long as this server
local closing = false

-- Add an entry whenever PlayerDataTypes.Version is bumped: [fromVersion] = function(data) ... end
local Migrations: { [number]: (data: any) -> () } = {}

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function keyFor(player: Player): string
	return D.KeyPrefix .. player.UserId
end

local function backoff(attempt: number)
	local base = math.min(16, 2 ^ attempt)
	task.wait(base + math.random() * base * 0.5) -- exponential backoff with jitter
end

-- Migrates, fills missing fields from the template and clamps anything out of range.
local function sanitize(raw: any): PlayerDataTypes.PlayerData
	local template = PlayerDataTypes.NewDefault()
	local data = if typeof(raw) == "table" then raw else template
	local version = if typeof(data.Version) == "number" then data.Version else 1
	while version < PlayerDataTypes.Version do
		local migrate = Migrations[version]
		if migrate then
			migrate(data)
		end
		version += 1
	end
	data.Version = PlayerDataTypes.Version

	local function reconcile(target: any, source: any)
		for key, default in source do
			if typeof(target[key]) ~= typeof(default) then
				target[key] = deepCopy(default)
			elseif typeof(default) == "table" then
				reconcile(target[key], default)
			end
		end
	end
	reconcile(data, template)

	for _, key in { "Points", "LifetimeTotalShredded", "RunTotalShredded", "VaultRemainingBalance", "Rebirths" } do
		if not Validation.IsFiniteNumber(data[key]) or data[key] < 0 then
			data[key] = (template :: any)[key]
		end
	end
	data.VaultRemainingBalance = math.clamp(math.floor(data.VaultRemainingBalance), 0, EconomyConfig.VaultStartingBalance)
	data.Rebirths = math.floor(data.Rebirths)
	data.PermanentMultiplier = RebirthConfig.GetMultiplier(data.Rebirths) -- always derived from config
	for id, level in data.Upgrades do
		local def = UpgradeConfig.Upgrades[id]
		if not def or not Validation.IsFiniteNumber(level) then
			data.Upgrades[id] = nil
		else
			data.Upgrades[id] = math.clamp(math.floor(level), 0, def.MaxLevel)
		end
	end
	return data
end

-- Writes the profile. Saves to one key are strictly serialised, and a save only goes through while
-- this server still owns the session lock. `release` writes the final save and removes the lock.
local function save(player: Player, release: boolean): boolean
	local profile = profiles[player]
	if not profile or profile.Released then
		return false
	end
	while profile.Saving do
		task.wait(0.1)
	end
	if profile.Released then
		return false
	end
	profile.Saving = true
	if release then
		profile.Released = true
	end
	local snapshot = deepCopy(profile.Data) -- taken after the queue wait, so it is the newest state
	local success = false
	local dataStore = store

	if profile.Temporary then
		success = false -- a profile that failed to load is never written
	elseif not dataStore then
		memoryStore[keyFor(player)] = snapshot
		success = true
	else
		for attempt = 1, D.MaxRetries do
			local lostLock = false
			local ok, err = pcall(function()
				dataStore:UpdateAsync(keyFor(player), function(stored)
					stored = if typeof(stored) == "table" then stored else {}
					local lock = stored.Lock
					lostLock = typeof(lock) ~= "table" or lock.Id ~= profile.LockId
					if lostLock then
						return nil -- another server took the session: write nothing
					end
					stored.Data = snapshot
					stored.Lock = if release then nil else { Id = profile.LockId, Time = os.time() }
					return stored, { player.UserId }
				end)
			end)
			if ok then
				success = not lostLock
				if lostLock then
					profile.Temporary = true
					warn(string.format("[PlayerData] %s lost its session lock; saving stopped.", player.Name))
					if player.Parent == Players then
						player:Kick("Your data was opened in another server. This session was closed to protect your progress.")
					end
				end
				break
			end
			warn(string.format("[PlayerData] Save attempt %d failed for %s: %s", attempt, player.Name, tostring(err)))
			if attempt == D.MaxRetries or (closing and not release) then
				break
			end
			if closing then
				task.wait(1)
			else
				backoff(attempt)
			end
		end
	end

	profile.Saving = false
	return success
end

local function startAutosave(player: Player, profile)
	task.spawn(function()
		task.wait(math.random() * D.AutosaveInterval) -- stagger so players and servers don't write together
		while profiles[player] == profile and not profile.Released do
			save(player, false) -- also refreshes the session lock
			task.wait(D.AutosaveInterval)
		end
	end)
end

-- Loads (and session-locks) a profile. Returns nil only if the player left or was kicked.
function PlayerDataService.Load(player: Player): PlayerDataTypes.PlayerData?
	if profiles[player] then
		return profiles[player].Data
	end
	local profile = { Data = PlayerDataTypes.NewDefault(), LockId = HttpService:GenerateGUID(false), Temporary = false, Saving = false, Released = false }
	local dataStore = store

	if not dataStore then
		profile.Data = sanitize(deepCopy(memoryStore[keyFor(player)]))
		profile.Temporary = not RunService:IsStudio() -- a live server with no store must never pretend to save
	else
		local loaded = false
		for attempt = 1, D.MaxRetries do
			local lockedElsewhere = false
			local ok, result = pcall(function()
				return dataStore:UpdateAsync(keyFor(player), function(stored)
					stored = if typeof(stored) == "table" then stored else {}
					local lock = stored.Lock
					lockedElsewhere = typeof(lock) == "table" and lock.Id ~= profile.LockId and os.time() - (lock.Time or 0) < D.SessionLockTimeout
					if lockedElsewhere then
						return nil -- another server still owns this profile: change nothing
					end
					stored.Lock = { Id = profile.LockId, Time = os.time() }
					return stored, { player.UserId }
				end)
			end)
			if ok and not lockedElsewhere and typeof(result) == "table" then
				profile.Data = sanitize(result.Data)
				loaded = true
				break
			end
			if not ok then
				warn(string.format("[PlayerData] Load attempt %d failed for %s: %s", attempt, player.Name, tostring(result)))
			end
			if player.Parent ~= Players then
				return nil
			end
			if attempt < D.MaxRetries then
				if lockedElsewhere then
					task.wait(D.LockedRetryDelay)
				else
					backoff(attempt)
				end
			end
		end
		if not loaded then
			-- Never let default data overwrite a real save: either leave, or play a session that is never written.
			warn(string.format("[PlayerData] Could not load %s; no data was changed.", player.Name))
			if D.OnLoadFailure == "Kick" then
				player:Kick("Your saved data could not be loaded safely, so nothing was changed. Please rejoin in a minute.")
				return nil
			end
			profile.Temporary = true
			Remotes.Notify(player, "Error", "Your save could not be loaded. You can play, but this session will NOT be saved. Rejoin to retry.")
		end
	end

	profiles[player] = profile
	player:SetAttribute("DataTemporary", profile.Temporary)
	if store and not profile.Temporary then
		startAutosave(player, profile)
	end
	return profile.Data
end

function PlayerDataService.Get(player: Player): PlayerDataTypes.PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function PlayerDataService.IsTemporary(player: Player): boolean
	local profile = profiles[player]
	return profile == nil or profile.Temporary
end

function PlayerDataService.UsesRealStore(): boolean
	return store ~= nil
end

function PlayerDataService.SaveSoon(player: Player)
	task.spawn(save, player, false)
end

-- Final save + unlock. Safe to call more than once (PlayerRemoving and BindToClose both do).
function PlayerDataService.Release(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	save(player, true) -- no-op if a release is already under way
	while profile.Saving do
		task.wait(0.1) -- another thread may still be writing the final save
	end
	if profiles[player] == profile then
		profiles[player] = nil
	end
end

-- Pushes the fast-changing numbers to the client as Player attributes (no remote traffic,
-- and setting an unchanged attribute replicates nothing).
function PlayerDataService.Replicate(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = profile.Data
	player:SetAttribute("Points", math.floor(data.Points))
	player:SetAttribute("VaultRemaining", data.VaultRemainingBalance)
	player:SetAttribute("LifetimeShredded", data.LifetimeTotalShredded)
	player:SetAttribute("RunShredded", data.RunTotalShredded)
	player:SetAttribute("Rebirths", data.Rebirths)
	player:SetAttribute("PermanentMultiplier", data.PermanentMultiplier)
	player:SetAttribute("MachineTierMax", #data.UnlockedMachines)
	for id in UpgradeConfig.Upgrades do
		player:SetAttribute("Upg_" .. id, data.Upgrades[id] or 0)
	end
end

function PlayerDataService.ReplicateCosmetics(player: Player)
	local profile = profiles[player]
	if profile then
		player:SetAttribute("Cosmetics", HttpService:JSONEncode({ Unlocked = profile.Data.UnlockedCosmetics, Selected = profile.Data.SelectedCosmetics }))
	end
end

function PlayerDataService.Init()
	if RunService:IsStudio() and not D.SaveInStudio then
		print("[PlayerData] Studio session: in-memory data only (GameConfig.Data.SaveInStudio = false).")
	else
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(D.StoreName)
		end)
		if ok then
			store = result
		else
			warn("[PlayerData] Data store unavailable; sessions will not be saved: " .. tostring(result))
		end
	end

	game:BindToClose(function()
		closing = true
		for player in profiles do
			task.spawn(PlayerDataService.Release, player)
		end
		local deadline = os.clock() + 25
		while next(profiles) and os.clock() < deadline do
			task.wait(0.2)
		end
	end)
end

return PlayerDataService
