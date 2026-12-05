export type CashType = {
	Name: string,
	Value: number?, -- dollars taken from the pile (nil when FillsCapacity)
	FillsCapacity: boolean?, -- grabs as much as the player can still carry
	RequiredCapacity: number, -- carry capacity needed before the player can lift it
	PointsBonus: number, -- point multiplier applied to these dollars when shredded
	Size: Vector3, Color: Color3, Bands: number, Golden: boolean?,
}

local GREEN = Color3.fromRGB(121, 168, 104)
local GOLD = Color3.fromRGB(255, 205, 70)

local EconomyConfig = {
	VaultStartingBalance = 1_000_000_000,
	PointsPerDollar = 1,
	VaultRestockDelay = 8, -- seconds between "vault cleared" and a fresh shipment

	Collectibles = {
		ActivePerVault = 12, -- pooled collectible objects per vault
		RespawnDelay = 1.5,
		SpecialChance = 0.03,
		RankWeights = { 0.85, 0.15 }, -- spawn odds: biggest liftable bundle, then the next one down
	},

	-- A pickup gives min(Value, free capacity, money left in the pile), so big bundles can be part-grabbed.
	CashOrder = { "LooseBills", "SmallStack", "LargeBundle", "HeavyBundle" }, -- smallest to largest
	CashTypes = {
		LooseBills = { Name = "Loose Bills", Value = 1_000, RequiredCapacity = 0, PointsBonus = 1, Size = Vector3.new(2.4, 0.5, 1.2), Color = Color3.fromRGB(133, 187, 101), Bands = 0 },
		SmallStack = { Name = "Small Cash Stack", Value = 30_000, RequiredCapacity = 8_000, PointsBonus = 1, Size = Vector3.new(2.8, 1.3, 1.4), Color = GREEN, Bands = 1 },
		LargeBundle = { Name = "Large Cash Bundle", Value = 1_000_000, RequiredCapacity = 250_000, PointsBonus = 1, Size = Vector3.new(3.8, 2.3, 2.6), Color = GREEN, Bands = 2 },
		HeavyBundle = { Name = "Heavy Cash Bundle", Value = 35_000_000, RequiredCapacity = 8_000_000, PointsBonus = 1, Size = Vector3.new(5.2, 3.4, 3.8), Color = Color3.fromRGB(104, 150, 92), Bands = 2 },
		SpecialBundle = { Name = "Special Cash Bundle", FillsCapacity = true, RequiredCapacity = 0, PointsBonus = 3, Size = Vector3.new(3.2, 2, 2.2), Color = GOLD, Bands = 1, Golden = true },
		JackpotBundle = { Name = "Jackpot Bundle", FillsCapacity = true, RequiredCapacity = 0, PointsBonus = 10, Size = Vector3.new(4.6, 3, 3.2), Color = GOLD, Bands = 2, Golden = true },
	} :: { [string]: CashType },

	Milestones = { 1e6, 1e7, 1e8, 5e8, 1e9, 5e9, 2.5e10, 1e11 }, -- lifetime dollars destroyed
}

return EconomyConfig
