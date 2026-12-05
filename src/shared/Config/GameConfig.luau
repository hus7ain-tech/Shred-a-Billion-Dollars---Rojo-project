-- Global, non-economy settings. Every tunable in the game lives under Shared/Config.
local GameConfig = {
	MaxPlots = 8, -- also set Game Settings > Max Players to this
	WorldOrigin = CFrame.new(0, 60, 0), -- the complex is generated here, clear of any baseplate

	Vault = {
		Width = 80, Depth = 64, Height = 28, WallThickness = 2,
		DoorWidth = 16, DoorHeight = 16,
		Spacing = 8, CorridorWidth = 30, CorridorHeight = 20,
		PoolOffset = Vector3.new(-18, 0, -9), -- relative to the vault floor centre
		PoolRadius = Vector2.new(17, 14),
		ShredderOffset = Vector3.new(26, 0, -9),
		LightBrightness = 1.8,
		AccentColors = {
			Color3.fromRGB(255, 196, 0), Color3.fromRGB(0, 170, 255), Color3.fromRGB(255, 85, 85), Color3.fromRGB(85, 220, 120),
			Color3.fromRGB(200, 110, 255), Color3.fromRGB(255, 140, 40), Color3.fromRGB(60, 220, 210), Color3.fromRGB(255, 120, 190),
		},
	},

	Interaction = {
		PickupDistance = 10, FeedDistance = 12, AutoFeedDistance = 11, TerminalDistance = 10,
		ValidationSlack = 8, -- extra studs the server tolerates for latency
	},

	Movement = {
		SprintMultiplier = 1.45,
		CarryPenalty = 0.25, -- fraction of speed lost with a full load
		MaxWalkSpeed = 90,
		StaminaSeconds = 6, StaminaPerLevel = 0.5, StaminaRegenSeconds = 4,
	},

	Data = {
		StoreName = "ShredABillion_PlayerData_v1", KeyPrefix = "User_",
		AutosaveInterval = 120, -- must stay well below SessionLockTimeout (autosaves refresh the lock)
		SessionLockTimeout = 900,
		MaxRetries = 5, LockedRetryDelay = 6,
		SaveInStudio = false, -- false: Studio sessions use in-memory data and never touch live saves
		OnLoadFailure = "Temporary", -- "Temporary" (play unsaved, clearly warned) or "Kick"
	},

	RateLimits = { Pickup = 0.08, Feed = 0.3, Purchase = 0.08, PowerUp = 0.3, Rebirth = 1, Cosmetic = 0.25 },
	Leaderboard = { RefreshInterval = 120, TopCount = 10, StorePrefix = "ShredABillion_LB_v1_" },

	-- PLACEHOLDER AUDIO. "" = silent. The rbxasset paths are stock client clips (unverified here);
	-- replace all of these with Creator Store ids ("rbxassetid://123"). Shredder loops need real assets.
	Sounds = {
		Pickup = "rbxasset://sounds/clickfast.mp3",
		Feed = "rbxasset://sounds/Kerplunk.mp3",
		Purchase = "rbxasset://sounds/electronicpingshort.mp3",
		Error = "rbxasset://sounds/button.mp3",
		Milestone = "rbxasset://sounds/electronicpingshort.mp3",
		Rebirth = "rbxasset://sounds/collide.mp3",
		PowerUp = "rbxasset://sounds/electronicpingshort.mp3",
		PowerUpEnd = "rbxasset://sounds/flashbulb.mp3",
		Event = "rbxasset://sounds/electronicpingshort.mp3",
		ShredderLoop = "", ShredderStart = "", ShredderStop = "",
	} :: { [string]: string },
}

return GameConfig
