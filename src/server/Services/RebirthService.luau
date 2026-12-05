local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local RebirthConfig = require(Shared.Config.RebirthConfig)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local FormatNumber = require(Shared.Utilities.FormatNumber)
local Validation = require(Shared.Utilities.Validation)
local Remotes = require(Shared.Remotes)
local PlayerDataService = require(script.Parent.PlayerDataService)
local UpgradeService = require(script.Parent.UpgradeService)
local VaultService = require(script.Parent.VaultService)

-- Rebirth: trade the current run for a permanent point multiplier. Lifetime totals, statistics,
-- power-up unlocks and cosmetics are never touched.
local RebirthService = {}

local limiter = Validation.NewRateLimiter(GameConfig.RateLimits.Rebirth)

local function onRequest(player: Player)
	if not limiter.Check(player) then
		return
	end
	local data = PlayerDataService.Get(player)
	if not data or not VaultService.GetVault(player) then
		return
	end
	local tier = RebirthConfig.GetTier(data.Rebirths + 1)
	if (data :: any)[RebirthConfig.RequirementStat] < tier.Requirement then
		Remotes.Notify(player, "Error", string.format("Destroy %s to unlock the next rebirth.", FormatNumber.Money(tier.Requirement)))
		return
	end

	-- Permanent progress
	data.Rebirths += 1
	data.PermanentMultiplier = tier.Multiplier
	data.Statistics.TotalRebirths += 1
	-- Run progress
	data.Points = 0
	data.RunTotalShredded = 0
	for id, def in UpgradeConfig.Upgrades do
		if def.ResetOnRebirth then
			data.Upgrades[id] = 0
		end
	end

	VaultService.ResetRun(player) -- drops carried cash and hopper contents, refills the vault and the pile
	UpgradeService.FireChanged(player, nil) -- everything derived from upgrade levels is recalculated
	PlayerDataService.Replicate(player)
	PlayerDataService.SaveSoon(player)
	Remotes.Notify(player, "Rebirth", string.format("REBIRTH %d! Points are now permanently x%s.", data.Rebirths, tostring(tier.Multiplier)))
end

-- Called by ShredderService after `amount` dollars were destroyed: announces lifetime milestones
-- and the moment the next rebirth becomes available.
function RebirthService.OnProgress(player: Player, data, amount: number)
	local lifetime = data.LifetimeTotalShredded
	for _, milestone in EconomyConfig.Milestones do
		if lifetime - amount < milestone and lifetime >= milestone then
			Remotes.Notify(player, "Milestone", "Milestone: " .. FormatNumber.Money(milestone) .. " destroyed!")
		end
	end
	local requirement = RebirthConfig.GetTier(data.Rebirths + 1).Requirement
	local progress = data[RebirthConfig.RequirementStat]
	if progress - amount < requirement and progress >= requirement then
		Remotes.Notify(player, "RebirthAvailable", "Rebirth unlocked! Use the rebirth terminal.")
	end
end

function RebirthService.Start()
	Remotes.Get("RequestRebirth").OnServerEvent:Connect(onRequest)
end

return RebirthService
