local FormatNumber = require(script.Parent.Parent.Utilities.FormatNumber)

local rgb = Color3.fromRGB
local M = Enum.Material

-- Cosmetics never change gameplay numbers. Unlock = nil (free), { Cost = points } (bought once),
-- or a progress gate: { Rebirths = n } / { Lifetime = dollars } / { MachineTier = n }.
local CosmeticConfig = {
	Slots = { "VaultTheme", "Lighting", "ShredderSkin", "MoneyStyle" },
	SlotNames = { VaultTheme = "Vault walls and floor", Lighting = "Lighting colour", ShredderSkin = "Shredder skin", MoneyStyle = "Money pile" },
	Defaults = { VaultTheme = "Steel", Lighting = "CoolWhite", ShredderSkin = "Industrial", MoneyStyle = "Classic" },
	Items = {
		VaultTheme = {
			{ Id = "Steel", Name = "Brushed Steel", Wall = rgb(104, 110, 120), WallMaterial = M.Metal, Floor = rgb(40, 43, 49), FloorMaterial = M.DiamondPlate, Trim = rgb(66, 70, 78) },
			{ Id = "Bunker", Name = "Bunker Concrete", Wall = rgb(118, 116, 110), WallMaterial = M.Concrete, Floor = rgb(70, 70, 68), FloorMaterial = M.Concrete, Trim = rgb(52, 54, 58), Unlock = { Cost = 250_000 } },
			{ Id = "Copper", Name = "Oxidised Copper", Wall = rgb(72, 128, 112), WallMaterial = M.CorrodedMetal, Floor = rgb(60, 48, 40), FloorMaterial = M.Metal, Trim = rgb(150, 92, 58), Unlock = { Rebirths = 1 } },
			{ Id = "Gold", Name = "Gold Reserve", Wall = rgb(190, 150, 60), WallMaterial = M.Metal, Floor = rgb(30, 28, 26), FloorMaterial = M.Marble, Trim = rgb(230, 190, 90), Unlock = { Rebirths = 3 } },
		},
		Lighting = {
			{ Id = "CoolWhite", Name = "Cool White", Color = rgb(235, 244, 255) },
			{ Id = "Amber", Name = "Amber", Color = rgb(255, 190, 110), Unlock = { Cost = 100_000 } },
			{ Id = "Emerald", Name = "Emerald", Color = rgb(130, 255, 170), Unlock = { Lifetime = 5e8 } },
			{ Id = "Crimson", Name = "Crimson", Color = rgb(255, 90, 90), Unlock = { Rebirths = 1 } },
		},
		ShredderSkin = {
			{ Id = "Industrial", Name = "Industrial", Body = rgb(88, 94, 104), Accent = rgb(240, 190, 20), Glow = rgb(255, 200, 60) },
			{ Id = "Hazard", Name = "Hazard", Body = rgb(230, 180, 30), Accent = rgb(30, 30, 30), Glow = rgb(255, 120, 0), Unlock = { Cost = 1_000_000 } },
			{ Id = "Midnight", Name = "Midnight", Body = rgb(28, 30, 40), Accent = rgb(80, 120, 255), Glow = rgb(90, 160, 255), Unlock = { MachineTier = 3 } },
			{ Id = "GoldPlated", Name = "Gold Plated", Body = rgb(212, 175, 55), Accent = rgb(250, 250, 250), Glow = rgb(255, 230, 140), Unlock = { Rebirths = 2 } },
		},
		MoneyStyle = {
			{ Id = "Classic", Name = "Classic Green", Colors = { rgb(108, 153, 96), rgb(121, 168, 104), rgb(97, 140, 88) } },
			{ Id = "Vintage", Name = "Vintage", Colors = { rgb(150, 160, 120), rgb(164, 170, 128), rgb(138, 146, 110) }, Unlock = { Cost = 5_000_000 } },
			{ Id = "Golden", Name = "Golden", Colors = { rgb(230, 190, 70), rgb(240, 205, 90), rgb(215, 175, 60) }, Unlock = { Rebirths = 4 } },
		},
	},
}

-- stats = { Rebirths, Lifetime, MachineTier, Purchased = { ["Slot:Id"] = true } }. The server is the authority;
-- the client calls the same function only to draw the menu.
function CosmeticConfig.IsUnlocked(stats, slot: string, item): boolean
	local unlock = item.Unlock
	if not unlock then
		return true
	end
	if unlock.Cost then
		return stats.Purchased[slot .. ":" .. item.Id] == true
	end
	if unlock.Rebirths and stats.Rebirths < unlock.Rebirths then return false end
	if unlock.Lifetime and stats.Lifetime < unlock.Lifetime then return false end
	if unlock.MachineTier and stats.MachineTier < unlock.MachineTier then return false end
	return true
end

function CosmeticConfig.DescribeUnlock(unlock): string
	if unlock.Rebirths then return "Rebirth " .. unlock.Rebirths end
	if unlock.Lifetime then return FormatNumber.Money(unlock.Lifetime) .. " lifetime" end
	if unlock.MachineTier then return "Machine tier " .. unlock.MachineTier end
	return "Locked"
end

return CosmeticConfig
