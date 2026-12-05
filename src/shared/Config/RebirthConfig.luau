export type RebirthTier = { Requirement: number, Multiplier: number }

local RebirthConfig = {
	RequirementStat = "LifetimeTotalShredded", -- or "RunTotalShredded"
	Tiers = {
		{ Requirement = 1e9, Multiplier = 2 },
		{ Requirement = 5e9, Multiplier = 3 },
		{ Requirement = 25e9, Multiplier = 5 },
		{ Requirement = 100e9, Multiplier = 10 },
	} :: { RebirthTier },
	-- Beyond the table: requirement x4 and multiplier +5 per rebirth.
	BeyondRequirementGrowth = 4,
	BeyondMultiplierStep = 5,
}

-- Requirement and reward for reaching rebirth number `rebirthNumber` (1-based).
function RebirthConfig.GetTier(rebirthNumber: number): RebirthTier
	local tiers = RebirthConfig.Tiers
	if rebirthNumber <= #tiers then
		return tiers[rebirthNumber]
	end
	local last, extra = tiers[#tiers], rebirthNumber - #tiers
	return {
		Requirement = last.Requirement * RebirthConfig.BeyondRequirementGrowth ^ extra,
		Multiplier = last.Multiplier + RebirthConfig.BeyondMultiplierStep * extra,
	}
end

function RebirthConfig.GetMultiplier(rebirths: number): number
	return if rebirths <= 0 then 1 else RebirthConfig.GetTier(rebirths).Multiplier
end

return RebirthConfig
