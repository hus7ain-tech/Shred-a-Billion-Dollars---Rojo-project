local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local Validation = require(Shared.Utilities.Validation)
local Remotes = require(Shared.Remotes)
local PlayerDataService = require(script.Parent.PlayerDataService)

-- Single purchase path for every upgrade and power-up unlock. The client sends only an upgrade id;
-- level, cost and effect all come from server data and shared config.
local UpgradeService = {}

local listeners = {}
local limiter = Validation.NewRateLimiter(GameConfig.RateLimits.Purchase)

-- callback(player, id): id is nil when every upgrade changed at once (rebirth).
function UpgradeService.OnChanged(callback: (player: Player, id: string?) -> ())
	table.insert(listeners, callback)
end

function UpgradeService.FireChanged(player: Player, id: string?)
	for _, callback in listeners do
		task.spawn(callback, player, id)
	end
end

function UpgradeService.GetLevel(player: Player, id: string): number
	local data = PlayerDataService.Get(player)
	return if data then (data.Upgrades[id] or 0) else 0
end

function UpgradeService.GetValue(player: Player, id: string): number
	return UpgradeConfig.GetValue(id, UpgradeService.GetLevel(player, id))
end

local function onPurchase(player: Player, id: unknown)
	if typeof(id) ~= "string" or not limiter.Check(player) then
		return
	end
	local def = UpgradeConfig.Upgrades[id]
	local data = PlayerDataService.Get(player)
	if not def or not data then
		return
	end
	local level = data.Upgrades[id] or 0
	if level >= def.MaxLevel then
		Remotes.Notify(player, "Error", def.Name .. " is already maxed.")
		return
	end
	local cost = UpgradeConfig.GetCost(id, level)
	if data.Points < cost then
		Remotes.Notify(player, "Error", "Not enough points for " .. def.Name .. ".")
		return
	end
	-- Deduct and grant in one step with no yields in between, so a request can never be half-applied.
	data.Points -= cost
	data.Upgrades[id] = level + 1
	PlayerDataService.Replicate(player)
	UpgradeService.FireChanged(player, id)
	local message = if def.Format == "Unlock" then string.sub(def.Name, 9) .. " unlocked!" else string.format("%s is now level %d", def.Name, level + 1)
	Remotes.Notify(player, "UpgradePurchased", message)
end

function UpgradeService.Start()
	Remotes.Get("PurchaseUpgrade").OnServerEvent:Connect(onPurchase)
end

return UpgradeService
