local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local PowerUpConfig = require(Shared.Config.PowerUpConfig)
local Validation = require(Shared.Utilities.Validation)
local Remotes = require(Shared.Remotes)
local CarryService = require(script.Parent.CarryService)
local CashService = require(script.Parent.CashService)
local UpgradeService = require(script.Parent.UpgradeService)
local VaultService = require(script.Parent.VaultService)

-- Temporary power-ups. The client sends only a power-up id; unlock state, cooldown, duration and
-- strength are all decided here. A power-up cannot be re-triggered while active or cooling down.
local PowerUpService = {}

-- state[player][id] = { Until = os.clock() when the effect ends, Ready = os.clock() when the cooldown ends, Strength }
local state: { [Player]: { [string]: any } } = {}
local limiter = Validation.NewRateLimiter(GameConfig.RateLimits.PowerUp)

-- Current strength of a power-up for this player, or 1 when it is not active.
function PowerUpService.GetMultiplier(player: Player, id: string): number
	local entry = state[player] and state[player][id]
	return if entry and os.clock() < entry.Until then entry.Strength else 1
end

local function activate(player: Player, id: unknown)
	if typeof(id) ~= "string" or not limiter.Check(player) then
		return
	end
	local def = PowerUpConfig.PowerUps[id]
	local playerState = state[player]
	if not def or not playerState then
		return
	end
	if UpgradeService.GetLevel(player, "Unlock_" .. id) < 1 then
		Remotes.Notify(player, "Error", def.Name .. " is locked. Unlock it in the upgrade menu.")
		return
	end
	local now = os.clock()
	local previous = playerState[id]
	if previous and now < previous.Ready then
		return -- still active or cooling down: no stacking, no early re-use
	end

	local duration = def.Duration + UpgradeService.GetValue(player, "FrenzyDuration")
	local strength = def.Multiplier + UpgradeService.GetValue(player, "FrenzyEffectiveness") * def.EffectScale
	local entry = { Until = now + duration, Ready = now + duration + def.Cooldown, Strength = strength }
	playerState[id] = entry
	-- Replicated timestamps use the shared server clock so the client can draw exact countdowns.
	local serverNow = Workspace:GetServerTimeNow()
	player:SetAttribute("PU_" .. id .. "_Until", serverNow + duration)
	player:SetAttribute("PU_" .. id .. "_Ready", serverNow + duration + def.Cooldown)

	if id == "SpeedFrenzy" then
		CarryService.SetSpeedModifier(player, id, strength)
	elseif id == "CashMagnet" then
		task.spawn(function()
			while state[player] == playerState and playerState[id] == entry and os.clock() < entry.Until do
				CashService.CollectNearby(player, strength) -- strength = radius in studs
				task.wait(0.35)
			end
		end)
	end
	-- Shredder Overdrive and Double Destruction are read by ShredderService through GetMultiplier.
	Remotes.Notify(player, "PowerUp", string.format("%s active for %ds!", def.Name, duration))

	task.delay(duration, function()
		if state[player] == playerState and playerState[id] == entry then
			if id == "SpeedFrenzy" then
				CarryService.SetSpeedModifier(player, id, nil)
			end
			Remotes.Notify(player, "PowerUpExpired", def.Name .. " wore off.")
		end
	end)
end

function PowerUpService.Init()
	VaultService.OnReady(function(player: Player)
		state[player] = {}
	end)
	VaultService.OnReleased(function(player: Player)
		state[player] = nil
	end)
end

function PowerUpService.Start()
	Remotes.Get("ActivatePowerUp").OnServerEvent:Connect(activate)
end

return PowerUpService
