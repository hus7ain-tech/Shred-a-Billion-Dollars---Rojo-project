local PowerUpConfig = {
	Order = { "SpeedFrenzy", "ShredderOverdrive", "CashMagnet", "DoubleDestruction" },
	-- Multiplier = starting strength. The Frenzy Power upgrade adds (its value * EffectScale).
	-- Cooldown starts when the effect ends. Each power-up is unlocked by the matching "Unlock_<id>" upgrade.
	PowerUps = {
		SpeedFrenzy = { Name = "Speed Frenzy", Short = "SPEED", Multiplier = 3, EffectScale = 1, Duration = 20, Cooldown = 90, Color = Color3.fromRGB(90, 200, 255) },
		ShredderOverdrive = { Name = "Shredder Overdrive", Short = "OVERDRIVE", Multiplier = 3, EffectScale = 1, Duration = 20, Cooldown = 120, Color = Color3.fromRGB(255, 140, 60) },
		CashMagnet = { Name = "Cash Magnet", Short = "MAGNET", Multiplier = 18, EffectScale = 10, Duration = 15, Cooldown = 120, Color = Color3.fromRGB(200, 120, 255) }, -- Multiplier = radius in studs
		DoubleDestruction = { Name = "Double Destruction", Short = "2X POINTS", Multiplier = 2, EffectScale = 0, Duration = 20, Cooldown = 180, Color = Color3.fromRGB(255, 210, 80) },
	},
}

return PowerUpConfig
