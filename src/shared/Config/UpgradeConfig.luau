export type Upgrade = {
	Name: string, Category: string, Description: string,
	MaxLevel: number, BaseCost: number, CostGrowth: number, -- cost = BaseCost * CostGrowth ^ level
	Base: number, Growth: number?, PerLevel: number?, -- value = Base * Growth ^ level  OR  Base + PerLevel * level
	Format: string, -- Money | Rate | Speed | Seconds | Multiplier | BonusSeconds | Bonus | Unlock
	ResetOnRebirth: boolean,
}

local UpgradeConfig = {}

UpgradeConfig.Order = {
	"CarryCapacity", "SprintSpeed", "PickupSpeed",
	"ShredderSpeed", "MotorPower", "Feeder", "ShredderMultiplier",
	"FrenzyDuration", "FrenzyEffectiveness",
	"Unlock_SpeedFrenzy", "Unlock_ShredderOverdrive", "Unlock_CashMagnet", "Unlock_DoubleDestruction",
}

UpgradeConfig.Upgrades = {
	CarryCapacity = { Name = "Carry Capacity", Category = "Player", Description = "Carry more cash per trip.", MaxLevel = 24, BaseCost = 6_000, CostGrowth = 1.7, Base = 3_000, Growth = 1.6, Format = "Money", ResetOnRebirth = true },
	SprintSpeed = { Name = "Movement Speed", Category = "Player", Description = "Move faster and sprint longer.", MaxLevel = 12, BaseCost = 6_000, CostGrowth = 2.1, Base = 16, PerLevel = 1, Format = "Speed", ResetOnRebirth = true },
	PickupSpeed = { Name = "Pickup Speed", Category = "Player", Description = "Shorter hold to grab cash.", MaxLevel = 8, BaseCost = 5_000, CostGrowth = 2.4, Base = 0.4, PerLevel = -0.05, Format = "Seconds", ResetOnRebirth = true },

	ShredderSpeed = { Name = "Blades (Shred Speed)", Category = "Shredder", Description = "Dollars destroyed per second.", MaxLevel = 24, BaseCost = 8_000, CostGrowth = 1.7, Base = 1_200, Growth = 1.6, Format = "Rate", ResetOnRebirth = true },
	MotorPower = { Name = "Motor (Hopper Size)", Category = "Shredder", Description = "How much cash the hopper can hold.", MaxLevel = 24, BaseCost = 5_000, CostGrowth = 1.7, Base = 9_000, Growth = 1.6, Format = "Money", ResetOnRebirth = true },
	Feeder = { Name = "Feeder", Category = "Shredder", Description = "Faster feeding. Level 3+ feeds automatically.", MaxLevel = 4, BaseCost = 40_000, CostGrowth = 8, Base = 0.8, PerLevel = -0.2, Format = "Seconds", ResetOnRebirth = true },
	ShredderMultiplier = { Name = "Point Multiplier", Category = "Shredder", Description = "More points per dollar shredded.", MaxLevel = 20, BaseCost = 15_000, CostGrowth = 2.2, Base = 1, PerLevel = 0.25, Format = "Multiplier", ResetOnRebirth = true },

	FrenzyDuration = { Name = "Frenzy Duration", Category = "Frenzy", Description = "Power-ups last longer.", MaxLevel = 10, BaseCost = 150_000, CostGrowth = 2.4, Base = 0, PerLevel = 2, Format = "BonusSeconds", ResetOnRebirth = true },
	FrenzyEffectiveness = { Name = "Frenzy Power", Category = "Frenzy", Description = "Power-ups hit harder.", MaxLevel = 5, BaseCost = 400_000, CostGrowth = 4, Base = 0, PerLevel = 0.2, Format = "Bonus", ResetOnRebirth = true },
	Unlock_SpeedFrenzy = { Name = "Unlock: Speed Frenzy", Category = "Frenzy", Description = "3x movement speed for 20s.", MaxLevel = 1, BaseCost = 25_000, CostGrowth = 1, Base = 0, PerLevel = 1, Format = "Unlock", ResetOnRebirth = false },
	Unlock_ShredderOverdrive = { Name = "Unlock: Shredder Overdrive", Category = "Frenzy", Description = "3x shredding speed for 20s.", MaxLevel = 1, BaseCost = 250_000, CostGrowth = 1, Base = 0, PerLevel = 1, Format = "Unlock", ResetOnRebirth = false },
	Unlock_CashMagnet = { Name = "Unlock: Cash Magnet", Category = "Frenzy", Description = "Pulls in nearby cash for 15s.", MaxLevel = 1, BaseCost = 2_500_000, CostGrowth = 1, Base = 0, PerLevel = 1, Format = "Unlock", ResetOnRebirth = false },
	Unlock_DoubleDestruction = { Name = "Unlock: Double Destruction", Category = "Frenzy", Description = "2x points for 20s.", MaxLevel = 1, BaseCost = 25_000_000, CostGrowth = 1, Base = 0, PerLevel = 1, Format = "Unlock", ResetOnRebirth = false },
} :: { [string]: Upgrade }

-- Round to three significant digits so costs and capacities read cleanly.
local function nice(value: number): number
	if value < 1000 then
		return math.floor(value + 0.5)
	end
	local magnitude = 10 ^ (math.floor(math.log10(value)) - 2)
	return math.floor(value / magnitude + 0.5) * magnitude
end

function UpgradeConfig.GetValue(id: string, level: number): number
	local def = UpgradeConfig.Upgrades[id]
	if def.Growth then
		return nice(def.Base * def.Growth ^ level)
	end
	return math.max(0, math.floor((def.Base + (def.PerLevel or 0) * level) * 100 + 0.5) / 100)
end

function UpgradeConfig.GetCost(id: string, level: number): number
	local def = UpgradeConfig.Upgrades[id]
	return nice(def.BaseCost * def.CostGrowth ^ level)
end

return UpgradeConfig
