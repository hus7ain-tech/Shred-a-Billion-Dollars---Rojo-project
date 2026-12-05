-- Server-wide events. Modifiers are read by other services through EventService.GetModifier(key):
--   Points (point multiplier), ShredSpeed, SpawnRate (collectible respawn speed), SpecialChance (golden bundle odds).
local EventConfig = {
	Enabled = true,
	FirstDelay = 120, -- seconds after server start
	IntervalMin = 180, IntervalMax = 300, -- cooldown between events
	Events = {
		{ Id = "MoneyRain", Name = "Money Rain", Description = "Cash respawns 3x faster!", Duration = 45, Weight = 3, Modifiers = { SpawnRate = 3 } },
		{ Id = "GoldenHour", Name = "Golden Hour", Description = "Golden bundles everywhere!", Duration = 45, Weight = 2, Modifiers = { SpecialChance = 8 } },
		{ Id = "MachineFrenzy", Name = "Machine Frenzy", Description = "Every shredder runs 2x faster!", Duration = 60, Weight = 3, Modifiers = { ShredSpeed = 2 } },
		{ Id = "DoublePoints", Name = "Double Points", Description = "All shredding earns 2x points!", Duration = 60, Weight = 3, Modifiers = { Points = 2 } },
		{ Id = "JackpotBundle", Name = "Jackpot Bundle", Description = "A 10x jackpot bundle landed in every vault!", Duration = 40, Weight = 1, Modifiers = {}, Jackpot = true },
		{ Id = "Blackout", Name = "Blackout", Description = "Lights out... rare cash appears.", Duration = 45, Weight = 2, Modifiers = { SpecialChance = 5 } },
	},
}

return EventConfig
