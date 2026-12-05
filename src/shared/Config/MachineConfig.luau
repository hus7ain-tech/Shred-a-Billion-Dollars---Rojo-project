export type Tier = { Id: string, Name: string, MinSpeedLevel: number, RollerSpeed: number }

local MachineConfig = {
	ProcessTick = 0.2, -- seconds between server processing steps (never per frame)
	AutoFeedLevel = 3, -- Feeder level at which cash is fed automatically
	OverloadFraction = 0.9, -- hopper fill that lights the red lamp
	-- Visual tier is driven by the Blades upgrade level. RollerSpeed is radians per second.
	Tiers = {
		{ Id = "StarterShredder", Name = "Basic Industrial Shredder", MinSpeedLevel = 0, RollerSpeed = 4 },
		{ Id = "ReinforcedShredder", Name = "Reinforced Shredder", MinSpeedLevel = 4, RollerSpeed = 7 },
		{ Id = "DualCutShredder", Name = "Dual-Cut Shredder", MinSpeedLevel = 9, RollerSpeed = 10 },
		{ Id = "HeavyDutyShredder", Name = "Heavy-Duty Shredder", MinSpeedLevel = 14, RollerSpeed = 14 },
		{ Id = "Annihilator", Name = "The Annihilator", MinSpeedLevel = 20, RollerSpeed = 19 },
	} :: { Tier },
}

function MachineConfig.GetTier(speedLevel: number): (number, Tier)
	local index = 1
	for i, tier in MachineConfig.Tiers do
		if speedLevel >= tier.MinSpeedLevel then
			index = i
		end
	end
	return index, MachineConfig.Tiers[index]
end

return MachineConfig
