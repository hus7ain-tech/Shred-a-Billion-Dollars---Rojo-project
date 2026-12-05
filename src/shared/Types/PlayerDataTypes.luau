local EconomyConfig = require(script.Parent.Parent.Config.EconomyConfig)
local UpgradeConfig = require(script.Parent.Parent.Config.UpgradeConfig)

export type Statistics = {
	TotalCashCollected: number, TotalBundlesShredded: number, TotalRebirths: number,
	TotalPointsEarned: number, VaultsCleared: number,
}

export type PlayerData = {
	Version: number,
	Points: number,
	LifetimeTotalShredded: number, -- never resets
	RunTotalShredded: number, -- resets on rebirth
	VaultRemainingBalance: number, -- dollars not yet destroyed (pile + carried + hopper)
	Rebirths: number,
	PermanentMultiplier: number, -- re-derived from RebirthConfig on load
	Upgrades: { [string]: number },
	UnlockedMachines: { string }, -- every machine tier ever reached
	UnlockedCosmetics: { [string]: boolean }, -- purchased cosmetics, keyed "Slot:Id"
	SelectedCosmetics: { [string]: string },
	Statistics: Statistics,
}

local PlayerDataTypes = {
	Version = 1, -- bump when the shape changes and add a migration in PlayerDataService
}

function PlayerDataTypes.NewDefault(): PlayerData
	local upgrades = {}
	for id in UpgradeConfig.Upgrades do
		upgrades[id] = 0
	end
	return {
		Version = PlayerDataTypes.Version,
		Points = 0,
		LifetimeTotalShredded = 0,
		RunTotalShredded = 0,
		VaultRemainingBalance = EconomyConfig.VaultStartingBalance,
		Rebirths = 0,
		PermanentMultiplier = 1,
		Upgrades = upgrades,
		UnlockedMachines = { "StarterShredder" },
		UnlockedCosmetics = {},
		SelectedCosmetics = {},
		Statistics = { TotalCashCollected = 0, TotalBundlesShredded = 0, TotalRebirths = 0, TotalPointsEarned = 0, VaultsCleared = 0 },
	}
end

return PlayerDataTypes
