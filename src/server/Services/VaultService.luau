local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local CosmeticConfig = require(Shared.Config.CosmeticConfig)
local FormatNumber = require(Shared.Utilities.FormatNumber)
local Validation = require(Shared.Utilities.Validation)
local Remotes = require(Shared.Remotes)
local EventService = require(script.Parent.EventService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PlotService = require(script.Parent.PlotService)

-- Owns the "vault session": which player holds which plot, the pile balance, cosmetics, and the
-- lifecycle events other services hook into (Ready, Released, RunReset, PileReset).
local VaultService = {}

-- vault = { Index, Plot, Owner, Data, Pile, RestockPending }
-- Pile = dollars physically in the pile. Invariant: Data.VaultRemainingBalance = Pile + carried + hopper.
local vaults: { [Player]: any } = {}
local loading: { [Player]: boolean } = {}
local callbacks = { Ready = {}, Released = {}, RunReset = {}, PileReset = {} }
local cosmeticLimiter = Validation.NewRateLimiter(GameConfig.RateLimits.Cosmetic)

-- Listeners run in registration order; one failing listener is reported and does not stop the others.
local function fire(name: string, ...)
	for _, callback in callbacks[name] do
		local ok, err = xpcall(callback, debug.traceback, ...)
		if not ok then
			warn(string.format("[VaultService] %s listener failed:\n%s", name, tostring(err)))
		end
	end
end

function VaultService.OnReady(callback) table.insert(callbacks.Ready, callback) end
function VaultService.OnReleased(callback) table.insert(callbacks.Released, callback) end
function VaultService.OnRunReset(callback) table.insert(callbacks.RunReset, callback) end -- rebirth: drop carried cash, hopper...
function VaultService.OnPileReset(callback) table.insert(callbacks.PileReset, callback) end -- pile is full again

function VaultService.GetVault(player: Player)
	return vaults[player]
end

function VaultService.GetVaults()
	return vaults
end

---------------------------------------------------------------------------------------------------
-- Cosmetics
---------------------------------------------------------------------------------------------------
local function findItem(slot: string, id: string?)
	for _, item in CosmeticConfig.Items[slot] or {} do
		if item.Id == id then
			return item
		end
	end
	return nil
end

local function paint(parts, color: Color3, material: Enum.Material?)
	for _, part in parts or {} do
		part.Color = color
		if material then
			part.Material = material
		end
		local light = part:FindFirstChildWhichIsA("Light")
		if light then
			light.Color = color
		end
	end
end

-- Recolours a plot from the selected cosmetics (nil = defaults). Looks only; never touches gameplay values.
function VaultService.ApplyCosmetics(plot, selected: { [string]: string }?)
	local function pick(slot: string)
		return findItem(slot, selected and selected[slot]) or findItem(slot, CosmeticConfig.Defaults[slot])
	end
	local theme, lighting, skin, money = pick("VaultTheme"), pick("Lighting"), pick("ShredderSkin"), pick("MoneyStyle")
	local painted = plot.Painted
	paint(painted.Wall, theme.Wall, theme.WallMaterial)
	paint(painted.Floor, theme.Floor, theme.FloorMaterial)
	paint(painted.Trim, theme.Trim)
	paint(painted.Light, lighting.Color)
	paint(painted.MachineBody, skin.Body)
	paint(painted.MachineAccent, skin.Accent)
	paint(painted.MachineGlow, skin.Glow)
	for index, part in painted.Money or {} do
		part.Color = money.Colors[index % #money.Colors + 1]
	end
end

local function onCosmeticAction(player: Player, slot: unknown, itemId: unknown)
	if typeof(slot) ~= "string" or typeof(itemId) ~= "string" or not cosmeticLimiter.Check(player) then
		return
	end
	local vault = vaults[player]
	local item = findItem(slot, itemId)
	if not vault or not item then
		return
	end
	local data = vault.Data
	local stats = { Rebirths = data.Rebirths, Lifetime = data.LifetimeTotalShredded, MachineTier = #data.UnlockedMachines, Purchased = data.UnlockedCosmetics }
	if not CosmeticConfig.IsUnlocked(stats, slot, item) then
		local cost = item.Unlock and item.Unlock.Cost
		if not cost then
			Remotes.Notify(player, "Error", item.Name .. " is still locked.")
			return
		end
		if data.Points < cost then
			Remotes.Notify(player, "Error", "Not enough points for " .. item.Name .. ".")
			return
		end
		data.Points -= cost
		data.UnlockedCosmetics[slot .. ":" .. itemId] = true
	end
	data.SelectedCosmetics[slot] = itemId
	VaultService.ApplyCosmetics(vault.Plot, data.SelectedCosmetics)
	PlayerDataService.Replicate(player)
	PlayerDataService.ReplicateCosmetics(player)
	Remotes.Notify(player, "UpgradePurchased", item.Name .. " equipped.")
end

-- Blackout event: dim every vault's fixtures (1 = normal).
local function setLightLevel(scale: number)
	for _, plot in PlotService.GetPlots() do
		for _, fixture in plot.Painted.Light or {} do
			fixture.Material = if scale < 1 then Enum.Material.SmoothPlastic else Enum.Material.Neon
			local light = fixture:FindFirstChildWhichIsA("Light")
			if light then
				light.Brightness = GameConfig.Vault.LightBrightness * scale
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Pile and run resets
---------------------------------------------------------------------------------------------------
-- Fresh $1B in the vault and the pile (restock or rebirth).
function VaultService.RefillVault(player: Player)
	local vault = vaults[player]
	if not vault then
		return
	end
	vault.Data.VaultRemainingBalance = EconomyConfig.VaultStartingBalance
	vault.Pile = EconomyConfig.VaultStartingBalance
	fire("PileReset", player, vault)
	PlayerDataService.Replicate(player)
end

-- Called by ShredderService when the last dollar is destroyed.
function VaultService.HandleEmptied(player: Player)
	local vault = vaults[player]
	if not vault or vault.RestockPending then
		return
	end
	vault.RestockPending = true
	vault.Data.Statistics.VaultsCleared += 1
	local delaySeconds = EconomyConfig.VaultRestockDelay
	Remotes.Notify(player, "VaultCleared", string.format("VAULT CLEARED! A fresh %s arrives in %ds.", FormatNumber.Money(EconomyConfig.VaultStartingBalance), delaySeconds))
	task.delay(delaySeconds, function()
		if vaults[player] ~= vault then
			return
		end
		vault.RestockPending = false
		if vault.Data.VaultRemainingBalance > 0 then
			return -- a rebirth already refilled it
		end
		VaultService.RefillVault(player)
		Remotes.Notify(player, "Restocked", "Vault restocked. Keep shredding!")
	end)
end

-- Called by RebirthService after it has reset the saved data.
function VaultService.ResetRun(player: Player)
	local vault = vaults[player]
	if not vault then
		return
	end
	fire("RunReset", player, vault)
	VaultService.RefillVault(player)
end

---------------------------------------------------------------------------------------------------
-- Session lifecycle
---------------------------------------------------------------------------------------------------
local function setup(player: Player)
	if vaults[player] or loading[player] then
		return
	end
	local plot = PlotService.Assign(player)
	if not plot then
		Remotes.Notify(player, "Error", "Every vault is occupied. You are spectating until one frees up.")
		return
	end
	loading[player] = true
	local data = PlayerDataService.Load(player) -- yields
	loading[player] = nil
	if not data or player.Parent ~= Players then
		PlayerDataService.Release(player)
		PlotService.Release(player)
		return
	end
	if data.VaultRemainingBalance <= 0 then
		data.VaultRemainingBalance = EconomyConfig.VaultStartingBalance -- left while a restock was pending
	end

	local vault = { Index = plot.Index, Plot = plot, Owner = player, Data = data, Pile = data.VaultRemainingBalance, RestockPending = false }
	vaults[player] = vault
	plot.SignLabel.Text = string.format("VAULT %02d  -  %s", plot.Index, player.DisplayName)
	VaultService.ApplyCosmetics(plot, data.SelectedCosmetics)
	PlayerDataService.Replicate(player)
	PlayerDataService.ReplicateCosmetics(player)
	fire("Ready", player, vault)
	task.spawn(PlotService.PlaceCharacter, player)
end

local function teardown(player: Player)
	loading[player] = nil
	local vault = vaults[player]
	if vault then
		vaults[player] = nil
		fire("Released", player, vault) -- services drop their state and reset the plot's visuals
		local plot = vault.Plot
		plot.SignLabel.Text = string.format("VAULT %02d  -  VACANT", plot.Index)
		VaultService.ApplyCosmetics(plot, nil)
	end
	PlayerDataService.Release(player) -- yields while the final save is written
	PlotService.Release(player)
	-- Hand the freed vault to a waiting spectator, if there is one.
	for _, other in Players:GetPlayers() do
		if other ~= player and not vaults[other] and not loading[other] then
			task.spawn(setup, other)
			break
		end
	end
end

function VaultService.Init()
	for _, plot in PlotService.GetPlots() do
		VaultService.ApplyCosmetics(plot, nil)
	end
	EventService.OnStarted(function(event)
		if event.Id == "Blackout" then
			setLightLevel(0.15)
		end
	end)
	EventService.OnEnded(function(event)
		if event.Id == "Blackout" then
			setLightLevel(1)
		end
	end)
end

function VaultService.Start()
	Remotes.Get("CosmeticAction").OnServerEvent:Connect(onCosmeticAction)
	Players.PlayerAdded:Connect(setup)
	Players.PlayerRemoving:Connect(teardown)
	for _, player in Players:GetPlayers() do
		task.spawn(setup, player)
	end
end

return VaultService
