local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local FormatNumber = require(Shared.Utilities.FormatNumber)
local Validation = require(Shared.Utilities.Validation)
local Remotes = require(Shared.Remotes)
local Build = require(script.Parent.Parent.World.Build)
local CarryService = require(script.Parent.CarryService)
local EventService = require(script.Parent.EventService)
local MoneyPoolService = require(script.Parent.MoneyPoolService)
local PlotService = require(script.Parent.PlotService)
local UpgradeService = require(script.Parent.UpgradeService)
local VaultService = require(script.Parent.VaultService)

local C = EconomyConfig.Collectibles
local I = GameConfig.Interaction
local BAND = Color3.fromRGB(236, 229, 202)
local GOLD = Color3.fromRGB(255, 220, 120)
local HIDDEN = { Transparency = 1, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false }

-- Collectible cash. Every vault owns a fixed pool of reusable objects ("slots") that are hidden,
-- re-skinned and moved instead of destroyed and re-created. A pickup moves dollars from the pile
-- to the player; nothing here creates or destroys money.
local CashService = {}

-- slot = { Body, Bands, Sparkle, Glow, Prompt, Used, Active, TypeId, Point }
local slotsByPlot: { [number]: { any } } = {}
local generation: { [number]: number } = {} -- bumped on every reset so stale respawn timers do nothing
local topTypeByPlot: { [number]: string } = {}
local rng = Random.new()
local pickupLimiter = Validation.NewRateLimiter(GameConfig.RateLimits.Pickup)

-- The biggest regular bundle this player is strong enough to lift.
local function topType(player: Player): string
	local capacity = CarryService.GetCapacity(player)
	local best = EconomyConfig.CashOrder[1]
	for _, id in EconomyConfig.CashOrder do
		if capacity >= EconomyConfig.CashTypes[id].RequiredCapacity then
			best = id
		end
	end
	return best
end

local function chooseType(player: Player): string
	if rng:NextNumber() < C.SpecialChance * EventService.GetModifier("SpecialChance") then
		return "SpecialBundle"
	end
	local capacity = CarryService.GetCapacity(player)
	local eligible = {}
	for _, id in EconomyConfig.CashOrder do
		if capacity >= EconomyConfig.CashTypes[id].RequiredCapacity then
			table.insert(eligible, id)
		end
	end
	local roll, cumulative = rng:NextNumber(), 0
	for rank, weight in C.RankWeights do -- rank 1 = the biggest liftable bundle
		cumulative += weight
		local id = eligible[#eligible - rank + 1]
		if id and roll <= cumulative then
			return id
		end
	end
	return eligible[#eligible]
end

local function hide(slot)
	slot.Active = false
	slot.Prompt.Enabled = false
	slot.Body.Transparency = 1
	for _, band in slot.Bands do
		band.Transparency = 1
	end
	slot.Sparkle.Enabled = false
	slot.Glow.Enabled = false
	if slot.Point then
		slot.Used[slot.Point] = nil
		slot.Point = nil
	end
end

-- Re-skins a pooled object as a cash type and puts it on a free spawn point at the pile's rim.
local function spawnCash(vault, slot, forcedType: string?)
	if slot.Active or vault.Pile <= 0 then
		return
	end
	local points = vault.Plot.Pool.SpawnPoints
	local free = {}
	for index in points do
		if not slot.Used[index] then
			table.insert(free, index)
		end
	end
	if #free == 0 then
		return
	end
	local point = free[rng:NextInteger(1, #free)]
	local typeId = forcedType or chooseType(vault.Owner)
	local def = EconomyConfig.CashTypes[typeId]
	local size, body = def.Size, slot.Body
	slot.Used[point] = true
	slot.Point, slot.TypeId, slot.Active = point, typeId, true

	body.Size = size
	body.CFrame = points[point] * CFrame.new(0, size.Y / 2, 0)
	body.Color = def.Color
	body.Material = if def.Golden then Enum.Material.Foil else Enum.Material.Fabric
	body.Transparency = 0
	for index, band in slot.Bands do
		if index <= def.Bands then
			band.Size = Vector3.new(size.X * 0.14, size.Y + 0.08, size.Z + 0.08)
			band.CFrame = body.CFrame * CFrame.new(if def.Bands == 1 then 0 else (index - 1.5) * size.X * 0.5, 0, 0)
			band.Transparency = 0
		else
			band.Transparency = 1
		end
	end
	slot.Sparkle.Enabled = def.Golden == true
	slot.Glow.Enabled = def.Golden == true
	slot.Prompt.ObjectText = if def.Value
		then string.format("%s (%s)", def.Name, FormatNumber.Money(def.Value))
		else string.format("%s (x%d points)", def.Name, def.PointsBonus)
	slot.Prompt.Enabled = true
	-- "Rare cash discovered", but not for every spawn while an event is flooding the vault with them.
	if def.Golden and (forcedType or EventService.GetModifier("SpecialChance") == 1) then
		Remotes.Notify(vault.Owner, "Rare", "A " .. def.Name .. " appeared in your vault!")
	end
end

local function respawnAll(vault)
	local index = vault.Index
	generation[index] = (generation[index] or 0) + 1
	topTypeByPlot[index] = topType(vault.Owner)
	for _, slot in slotsByPlot[index] do
		hide(slot)
	end
	for _, slot in slotsByPlot[index] do
		spawnCash(vault, slot)
	end
end

local function scheduleRespawn(vault, slot)
	local token = generation[vault.Index]
	task.delay(C.RespawnDelay / EventService.GetModifier("SpawnRate"), function()
		if generation[vault.Index] == token and VaultService.GetVault(vault.Owner) == vault then
			spawnCash(vault, slot)
		end
	end)
end

-- The only way cash leaves the pile. Everything is validated here; the client never sends an amount.
local function collect(player: Player, plotIndex: number, slot, viaMagnet: boolean): boolean
	local vault = VaultService.GetVault(player)
	if not vault or vault.Index ~= plotIndex then
		if not viaMagnet then
			Remotes.Notify(player, "Error", "That cash belongs to another vault.")
		end
		return false
	end
	if not slot.Active then
		return false -- already collected: a second trigger for the same object does nothing
	end
	if not viaMagnet then
		if not pickupLimiter.Check(player) then
			return false
		end
		if not Validation.IsWithin(player, slot.Body.Position, I.PickupDistance + I.ValidationSlack) or not CarryService.MovementLooksValid(player) then
			return false
		end
	end
	local def = EconomyConfig.CashTypes[slot.TypeId]
	local capacity = CarryService.GetCapacity(player)
	if capacity < def.RequiredCapacity then
		Remotes.Notify(player, "Error", def.Name .. " is too heavy. Upgrade your carry capacity.")
		return false
	end
	local free = capacity - CarryService.GetCarried(player)
	if free <= 0 then
		if not viaMagnet then
			Remotes.Notify(player, "BagFull", "You can't carry any more. Feed the shredder!")
		end
		return false
	end
	local amount = math.min(def.Value or free, free, vault.Pile)
	if amount <= 0 then
		return false
	end

	-- Commit. There are no yields between the checks above and these writes, so the transfer is atomic.
	local position = slot.Body.Position
	hide(slot)
	vault.Pile -= amount
	vault.Data.Statistics.TotalCashCollected += amount
	CarryService.Add(player, amount, amount * (def.PointsBonus - 1))
	MoneyPoolService.Update(vault.Plot, vault.Pile)
	Remotes.Notify(player, "Collected", nil, { Amount = amount, Position = position, Golden = def.Golden == true })
	scheduleRespawn(vault, slot)
	return true
end

-- Cash Magnet: collects every active object within `radius` of the player (same rules, no prompt needed).
function CashService.CollectNearby(player: Player, radius: number)
	local vault = VaultService.GetVault(player)
	local root = Validation.GetRoot(player)
	if not vault or not root then
		return
	end
	for _, slot in slotsByPlot[vault.Index] do
		if slot.Active and (slot.Body.Position - root.Position).Magnitude <= radius then
			if not collect(player, vault.Index, slot, true) then
				break -- bag full or pile empty
			end
		end
	end
end

function CashService.Init()
	-- Build the pooled objects once per vault.
	for index, plot in PlotService.GetPlots() do
		local folder = Instance.new("Folder")
		folder.Name = "Collectibles"
		local used = {} -- spawn points currently occupied, shared by this vault's slots
		local slots = {}
		for i = 1, C.ActivePerVault do
			local body = Build.Part(folder, "Cash", Vector3.one, plot.Origin, GOLD, Enum.Material.Fabric, HIDDEN)
			local bands = {
				Build.Part(folder, "Band", Vector3.one, plot.Origin, BAND, Enum.Material.SmoothPlastic, HIDDEN),
				Build.Part(folder, "Band", Vector3.one, plot.Origin, BAND, Enum.Material.SmoothPlastic, HIDDEN),
			}
			local sparkle = Instance.new("ParticleEmitter")
			sparkle.Enabled = false
			sparkle.Rate = 12
			sparkle.Lifetime = NumberRange.new(0.8, 1.2)
			sparkle.Speed = NumberRange.new(2, 4)
			sparkle.SpreadAngle = Vector2.new(180, 180)
			sparkle.Size = NumberSequence.new(0.4, 0)
			sparkle.Color = ColorSequence.new(GOLD)
			sparkle.LightEmission = 1
			sparkle.Parent = body
			local glow = Build.Light(body, "PointLight", GOLD, 1.5, 12, { Enabled = false })
			local prompt = Build.Prompt(body, "Grab", "Cash", 0.4, I.PickupDistance)
			prompt.Enabled = false
			local slot = { Body = body, Bands = bands, Sparkle = sparkle, Glow = glow, Prompt = prompt, Used = used, Active = false }
			-- Triggered fires on the server with the real player, so identity cannot be spoofed.
			prompt.Triggered:Connect(function(player: Player)
				collect(player, index, slot, false)
			end)
			slots[i] = slot
		end
		folder.Parent = plot.Model
		slotsByPlot[index] = slots
		generation[index] = 0
		MoneyPoolService.Update(plot, EconomyConfig.VaultStartingBalance) -- vacant vaults show a full pile
	end

	local function updatePrompts(vault)
		local hold = UpgradeService.GetValue(vault.Owner, "PickupSpeed")
		for _, slot in slotsByPlot[vault.Index] do
			slot.Prompt.HoldDuration = hold
		end
	end

	VaultService.OnReady(function(_, vault)
		MoneyPoolService.Update(vault.Plot, vault.Pile)
		updatePrompts(vault)
		respawnAll(vault)
	end)
	VaultService.OnPileReset(function(_, vault)
		MoneyPoolService.Update(vault.Plot, vault.Pile)
		respawnAll(vault)
	end)
	VaultService.OnReleased(function(_, vault)
		generation[vault.Index] += 1
		for _, slot in slotsByPlot[vault.Index] do
			hide(slot)
		end
		MoneyPoolService.Update(vault.Plot, EconomyConfig.VaultStartingBalance)
	end)
	UpgradeService.OnChanged(function(player: Player, id: string?)
		local vault = VaultService.GetVault(player)
		if not vault then
			return
		end
		if id == nil or id == "PickupSpeed" then
			updatePrompts(vault)
		end
		if id == "CarryCapacity" then
			local top = topType(player)
			if top ~= topTypeByPlot[vault.Index] then -- a bigger bundle just became liftable
				Remotes.Notify(player, "Milestone", "You can now lift " .. EconomyConfig.CashTypes[top].Name .. "s!")
				respawnAll(vault)
			end
		end
	end)
	-- Jackpot event: one slot in every occupied vault becomes a jackpot bundle.
	EventService.OnStarted(function(event)
		if event.Jackpot then
			for _, vault in VaultService.GetVaults() do
				local slot = slotsByPlot[vault.Index][1]
				hide(slot)
				spawnCash(vault, slot, "JackpotBundle")
			end
		end
	end)
end

return CashService
