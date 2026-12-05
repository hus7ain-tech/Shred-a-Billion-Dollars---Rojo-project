local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local MachineConfig = require(Shared.Config.MachineConfig)
local FormatNumber = require(Shared.Utilities.FormatNumber)
local Validation = require(Shared.Utilities.Validation)
local Remotes = require(Shared.Remotes)
local ShredderGenerator = require(script.Parent.Parent.World.Generators.ShredderGenerator)
local CarryService = require(script.Parent.CarryService)
local EventService = require(script.Parent.EventService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PlotService = require(script.Parent.PlotService)
local PowerUpService = require(script.Parent.PowerUpService)
local RebirthService = require(script.Parent.RebirthService)
local UpgradeService = require(script.Parent.UpgradeService)
local VaultService = require(script.Parent.VaultService)

local I = GameConfig.Interaction

-- The shredder. Cash fed in waits in the hopper and is destroyed at the machine's rate by one server
-- loop. Dollars leave the vault balance and points are awarded in the same step, exactly once.
local ShredderService = {}

-- machines[plotIndex] = { Vault, Hopper, Bonus, Active, Overload, Tier, Rate, BatchDollars, BatchPoints }
local machines: { [number]: any } = {}
local feedLimiter = Validation.NewRateLimiter(GameConfig.RateLimits.Feed)

local function setLamp(lamp: BasePart, on: boolean)
	local color: Color3 = lamp:GetAttribute("OnColor")
	lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	lamp.Color = if on then color else Color3.new(color.R * 0.25, color.G * 0.25, color.B * 0.25)
end

local function updatePanel(plot, m)
	local label = plot.Shredder.PanelLabel
	local vault = m.Vault
	if not vault then
		label.Text = "SHREDDER OFFLINE\nNO OPERATOR"
		return
	end
	local player = vault.Owner
	local level = UpgradeService.GetLevel(player, "ShredderSpeed")
	local tierIndex, tier = MachineConfig.GetTier(level)
	label.Text = string.format(
		"%s [T%d]\nBLADES LV %d  %s/s\nSTATUS: %s\nHOPPER %s / %s",
		string.upper(tier.Name), tierIndex, level, FormatNumber.Money(m.Rate),
		if m.Hopper > 0 then "SHREDDING" else "READY",
		FormatNumber.Money(m.Hopper), FormatNumber.Money(UpgradeService.GetValue(player, "MotorPower"))
	)
end

-- Machine activity drives everything players see and hear: blade spin (the client reads the Active
-- attribute), paper particles, the ready/active lamps and the motor sounds.
local function setActive(plot, m, active: boolean)
	if m.Active == active then
		return
	end
	m.Active = active
	local refs = plot.Shredder
	refs.Model:SetAttribute("Active", active)
	for _, emitter in refs.Emitters do
		emitter.Enabled = active
	end
	setLamp(refs.Lamps.Ready, not active)
	setLamp(refs.Lamps.Active, active)
	local sounds = refs.Sounds
	if sounds.ShredderLoop then
		sounds.ShredderLoop.Playing = active
	end
	local oneShot = if active then sounds.ShredderStart else sounds.ShredderStop
	if oneShot then
		oneShot:Play()
	end
end

local function setOverload(plot, m, overload: boolean)
	if m.Overload ~= overload then
		m.Overload = overload
		setLamp(plot.Shredder.Lamps.Overload, overload)
	end
end

-- Applies everything that depends on machine upgrades: visual tier, blade speed, feed time.
local function refreshMachine(vault)
	local plot, player = vault.Plot, vault.Owner
	local m = machines[plot.Index]
	local tierIndex, tier = MachineConfig.GetTier(UpgradeService.GetLevel(player, "ShredderSpeed"))
	if m.Tier ~= tierIndex then
		m.Tier = tierIndex
		ShredderGenerator.ApplyTier(plot.Shredder, tierIndex)
		local unlocked = vault.Data.UnlockedMachines
		if not table.find(unlocked, tier.Id) then
			table.insert(unlocked, tier.Id)
			Remotes.Notify(player, "Milestone", "New machine tier: " .. tier.Name .. "!")
			PlayerDataService.Replicate(player)
		end
	end
	m.Rate = UpgradeService.GetValue(player, "ShredderSpeed")
	plot.Shredder.Model:SetAttribute("Speed", tier.RollerSpeed)
	plot.Shredder.FeedPrompt.HoldDuration = UpgradeService.GetValue(player, "Feeder")
	updatePanel(plot, m)
end

-- Moves carried cash into the hopper. `auto` = triggered by the Feeder upgrade instead of the prompt.
local function feed(player: Player, plotIndex: number, auto: boolean)
	local vault = VaultService.GetVault(player)
	if not vault or vault.Index ~= plotIndex then
		if not auto then
			Remotes.Notify(player, "Error", "This is not your shredder.")
		end
		return
	end
	local plot, m = vault.Plot, machines[plotIndex]
	if not auto and (not feedLimiter.Check(player) or not CarryService.MovementLooksValid(player)) then
		return
	end
	if not Validation.IsWithin(player, plot.Shredder.FeedPosition, I.FeedDistance + I.ValidationSlack) then
		return
	end
	local carried = CarryService.GetCarried(player)
	if carried <= 0 then
		if not auto then
			Remotes.Notify(player, "Error", "You are not carrying any cash.")
		end
		return
	end
	local capacity = UpgradeService.GetValue(player, "MotorPower")
	local space = capacity - m.Hopper
	-- Auto-feed waits for room for the whole load (or an empty hopper) so it does not drip-feed every tick.
	if space <= 0 or (auto and space < carried and m.Hopper > 0) then
		if not auto then
			Remotes.Notify(player, "Error", "Hopper full. Wait for it to clear or upgrade the Motor.")
		end
		return
	end
	local amount = math.min(carried, space)
	local bonus = CarryService.Take(player, amount) -- the cash leaves the player before it enters the machine
	m.Hopper += amount
	m.Bonus += bonus
	vault.Data.Statistics.TotalBundlesShredded += 1
	setOverload(plot, m, m.Hopper >= capacity * MachineConfig.OverloadFraction)
	updatePanel(plot, m)
	Remotes.Notify(player, "Fed", nil, { Amount = amount, Target = plot.Shredder.HopperPosition })
end

-- One processing step for one machine: destroy up to (rate * dt) dollars from the hopper.
local function process(vault, m, dt: number)
	local player, data, plot = vault.Owner, vault.Data, vault.Plot
	local boost = PowerUpService.GetMultiplier(player, "ShredderOverdrive") * EventService.GetModifier("ShredSpeed")
	m.Rate = UpgradeService.GetValue(player, "ShredderSpeed") * boost
	local amount = math.min(m.Hopper, math.max(1, math.floor(m.Rate * dt)), data.VaultRemainingBalance)
	if amount <= 0 then
		m.Hopper, m.Bonus = 0, 0 -- nothing left in the vault to destroy; should not happen, but never loop on it
		return
	end
	local bonus = m.Bonus * (amount / m.Hopper)
	local multiplier = EconomyConfig.PointsPerDollar
		* UpgradeService.GetValue(player, "ShredderMultiplier")
		* data.PermanentMultiplier
		* PowerUpService.GetMultiplier(player, "DoubleDestruction")
		* EventService.GetModifier("Points")
	local points = (amount + bonus) * multiplier

	-- One atomic step: the same dollars leave the hopper and the vault, and are paid for once.
	m.Hopper -= amount
	m.Bonus -= bonus
	data.VaultRemainingBalance -= amount
	data.LifetimeTotalShredded += amount
	data.RunTotalShredded += amount
	data.Points += points
	data.Statistics.TotalPointsEarned += points
	m.BatchDollars += amount
	m.BatchPoints += points

	setActive(plot, m, true)
	local _, tier = MachineConfig.GetTier(UpgradeService.GetLevel(player, "ShredderSpeed"))
	plot.Shredder.Model:SetAttribute("Speed", tier.RollerSpeed * boost) -- blades visibly spin faster in overdrive
	setOverload(plot, m, m.Hopper >= UpgradeService.GetValue(player, "MotorPower") * MachineConfig.OverloadFraction)
	if m.Hopper <= 0 then
		m.Hopper, m.Bonus = 0, 0
		Remotes.Notify(player, "Shredded", string.format("Shredded %s  >  +%s points", FormatNumber.Money(m.BatchDollars), FormatNumber.Abbreviate(m.BatchPoints)))
		m.BatchDollars, m.BatchPoints = 0, 0
	end
	updatePanel(plot, m)
	PlayerDataService.Replicate(player)
	RebirthService.OnProgress(player, data, amount)
	if data.VaultRemainingBalance <= 0 then
		VaultService.HandleEmptied(player)
	end
end

local function step(dt: number)
	for index, m in machines do
		local vault = m.Vault
		if vault then
			local player = vault.Owner
			-- Auto-feed (Feeder level 3+): walking up to the conveyor with cash is enough.
			if UpgradeService.GetLevel(player, "Feeder") >= MachineConfig.AutoFeedLevel
				and CarryService.GetCarried(player) > 0
				and Validation.IsWithin(player, vault.Plot.Shredder.FeedPosition, I.AutoFeedDistance)
			then
				feed(player, index, true)
			end
			if m.Hopper > 0 then
				process(vault, m, dt)
			elseif m.Active then
				setActive(vault.Plot, m, false)
				m.Rate = UpgradeService.GetValue(player, "ShredderSpeed")
				updatePanel(vault.Plot, m)
			end
		end
	end
end

function ShredderService.Init()
	for index, plot in PlotService.GetPlots() do
		local m = { Vault = nil, Hopper = 0, Bonus = 0, Active = false, Overload = false, Tier = 1, Rate = 0, BatchDollars = 0, BatchPoints = 0 }
		machines[index] = m
		for _, lamp in plot.Shredder.Lamps do
			setLamp(lamp, false)
		end
		updatePanel(plot, m)
		plot.Shredder.FeedPrompt.Triggered:Connect(function(player: Player)
			feed(player, index, false)
		end)
	end

	VaultService.OnReady(function(_, vault)
		local m = machines[vault.Index]
		m.Vault, m.Hopper, m.Bonus, m.BatchDollars, m.BatchPoints = vault, 0, 0, 0, 0
		m.Tier = 0 -- forces the tier visuals to be applied from the saved upgrade level
		setLamp(vault.Plot.Shredder.Lamps.Ready, true)
		refreshMachine(vault)
	end)
	VaultService.OnReleased(function(_, vault)
		-- Cash still in the hopper was never deducted from the vault balance, so nothing is lost or duplicated.
		local plot, m = vault.Plot, machines[vault.Index]
		m.Vault, m.Hopper, m.Bonus, m.Tier, m.Rate = nil, 0, 0, 1, 0
		setActive(plot, m, false)
		setOverload(plot, m, false)
		setLamp(plot.Shredder.Lamps.Ready, false)
		ShredderGenerator.ApplyTier(plot.Shredder, 1)
		plot.Shredder.FeedPrompt.HoldDuration = 0.8
		updatePanel(plot, m)
	end)
	VaultService.OnRunReset(function(_, vault)
		local plot, m = vault.Plot, machines[vault.Index]
		m.Hopper, m.Bonus, m.BatchDollars, m.BatchPoints = 0, 0, 0, 0
		setActive(plot, m, false)
		setOverload(plot, m, false)
	end)
	UpgradeService.OnChanged(function(player: Player, id: string?)
		local vault = VaultService.GetVault(player)
		if vault and (id == nil or id == "ShredderSpeed" or id == "MotorPower" or id == "Feeder") then
			refreshMachine(vault)
		end
	end)
end

function ShredderService.Start()
	-- One loop for every machine, five times a second: never per frame, never one loop per player.
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(MachineConfig.ProcessTick)
			local now = os.clock()
			local dt = math.min(now - last, 1)
			last = now
			local ok, err = xpcall(step, debug.traceback, dt)
			if not ok then
				warn("[ShredderService] step failed:\n" .. tostring(err))
			end
		end
	end)
end

return ShredderService
