local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Validation = require(Shared.Utilities.Validation)
local Remotes = require(Shared.Remotes)
local UpgradeService = require(script.Parent.UpgradeService)
local VaultService = require(script.Parent.VaultService)

local M = GameConfig.Movement
local LAYERS = 5 -- carried cash shows as up to five stacked bundles on the player's back
local GREEN = Color3.fromRGB(121, 168, 104)
local BAND = Color3.fromRGB(236, 229, 202)

-- Owns what each player is carrying, the visible stack on their back, and their walk speed.
local CarryService = {}

-- state[player] = { Carried, Bonus, Sprinting, WantSprint, SprintScheduled, SpeedMods, Layers, Visible,
--                   Speed, LastPosition, LastTime, LastSpeed, Connection }
-- Bonus = extra "point-dollars" from golden bundles, paid out pro rata as the cash is shredded.
local state: { [Player]: any } = {}

-- Ten small welded parts per character (five bundles, five bands), toggled by transparency only.
local function buildStack(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "CarriedCash"
	local layers = {}
	for layer = 1, LAYERS do
		local offset = CFrame.new(0, -0.7 + (layer - 1) * 0.56, 0.95)
		layers[layer] = {}
		for index, spec in { { Vector3.new(2, 0.5, 1.05), GREEN, Enum.Material.Fabric }, { Vector3.new(0.36, 0.54, 1.09), BAND, Enum.Material.SmoothPlastic } } do
			local part = Instance.new("Part")
			part.Name = if index == 1 then "Bundle" else "Band"
			part.Size = spec[1]
			part.Color = spec[2]
			part.Material = spec[3]
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
			part.Transparency = 1
			part.CFrame = root.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Part0 = root
			weld.Part1 = part
			weld.C0 = offset
			weld.Parent = part
			part.Parent = model
			layers[layer][index] = part
		end
	end
	model.Parent = character
	return layers
end

-- Re-derives everything the player sees and feels from the carried amount:
-- HUD attributes, the visible stack and walk speed.
local function refresh(player: Player)
	local s = state[player]
	if not s then
		return
	end
	local capacity = CarryService.GetCapacity(player)
	local load = if capacity > 0 then math.clamp(s.Carried / capacity, 0, 1) else 0
	player:SetAttribute("Carrying", s.Carried)
	player:SetAttribute("Capacity", capacity)

	local visible = if s.Carried > 0 then math.max(1, math.ceil(load * LAYERS)) else 0
	if s.Layers and visible ~= s.Visible then
		s.Visible = visible
		for layer, parts in s.Layers do
			for _, part in parts do
				part.Transparency = if layer <= visible then 0 else 1
			end
		end
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid then
		local speed = UpgradeService.GetValue(player, "SprintSpeed") * (1 - M.CarryPenalty * load)
		if s.Sprinting then
			speed *= M.SprintMultiplier
		end
		for _, multiplier in s.SpeedMods do
			speed *= multiplier
		end
		speed = math.min(speed, M.MaxWalkSpeed)
		s.Speed = speed
		humanoid.WalkSpeed = speed
		local manager = character:FindFirstChildOfClass("ControllerManager")
		if manager then
			manager.BaseMoveSpeed = speed -- places that use the Character Controller Library
		end
	end
end

function CarryService.GetCapacity(player: Player): number
	return UpgradeService.GetValue(player, "CarryCapacity")
end

function CarryService.GetCarried(player: Player): number
	local s = state[player]
	return if s then s.Carried else 0
end

function CarryService.Add(player: Player, amount: number, bonus: number)
	local s = state[player]
	if s then
		s.Carried += amount
		s.Bonus += bonus
		refresh(player)
	end
end

-- Removes up to `amount` dollars and returns the matching share of the golden-bundle bonus.
function CarryService.Take(player: Player, amount: number): number
	local s = state[player]
	if not s or s.Carried <= 0 then
		return 0
	end
	amount = math.min(amount, s.Carried)
	local bonus = s.Bonus * (amount / s.Carried)
	s.Carried -= amount
	s.Bonus -= bonus
	if s.Carried <= 0 then
		s.Carried, s.Bonus = 0, 0
	end
	refresh(player)
	return bonus
end

-- Power-ups register a named speed multiplier; nil removes it.
function CarryService.SetSpeedModifier(player: Player, key: string, multiplier: number?)
	local s = state[player]
	if s then
		s.SpeedMods[key] = multiplier
		refresh(player)
	end
end

-- Coarse anti-teleport check, run before an interaction is rewarded: has the character moved further
-- since its last validated interaction than its own speed allows? Generous on purpose (lag, physics).
function CarryService.MovementLooksValid(player: Player): boolean
	local s = state[player]
	local root = Validation.GetRoot(player)
	if not s or not root then
		return false
	end
	local now, position = os.clock(), root.Position
	local speed = s.Speed or M.MaxWalkSpeed
	local valid = true
	if s.LastPosition then
		local allowed = math.max(speed, s.LastSpeed or speed) * 2 * (now - s.LastTime) + 16
		valid = (position - s.LastPosition).Magnitude <= allowed
	end
	s.LastPosition, s.LastTime, s.LastSpeed = position, now, speed
	return valid
end

function CarryService.Init()
	VaultService.OnReady(function(player: Player)
		local s = { Carried = 0, Bonus = 0, Sprinting = false, WantSprint = false, SprintScheduled = false, SpeedMods = {}, Visible = -1 }
		state[player] = s
		local function onCharacter(character: Model)
			s.Layers, s.Visible, s.LastPosition = nil, -1, nil
			local layers = buildStack(character) -- yields until the root part exists
			if state[player] == s and player.Character == character then
				s.Layers = layers
				refresh(player)
			end
		end
		s.Connection = player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			task.spawn(onCharacter, player.Character)
		end
		refresh(player)
	end)
	VaultService.OnReleased(function(player: Player)
		local s = state[player]
		if s then
			s.Connection:Disconnect()
			state[player] = nil
		end
	end)
	VaultService.OnRunReset(function(player: Player)
		local s = state[player]
		if s then
			s.Carried, s.Bonus = 0, 0
			refresh(player)
		end
	end)
	UpgradeService.OnChanged(function(player: Player)
		refresh(player)
	end)
end

function CarryService.Start()
	-- The client only says "I want to sprint" (a boolean); the server computes the speed.
	-- Requests are coalesced, so spamming the remote changes speed at most 20 times a second.
	Remotes.Get("SetSprinting").OnServerEvent:Connect(function(player: Player, want: unknown)
		local s = state[player]
		if not s or typeof(want) ~= "boolean" then
			return
		end
		s.WantSprint = want
		if not s.SprintScheduled then
			s.SprintScheduled = true
			task.delay(0.05, function()
				s.SprintScheduled = false
				if state[player] == s and s.Sprinting ~= s.WantSprint then
					s.Sprinting = s.WantSprint
					refresh(player)
				end
			end)
		end
	end)
end

return CarryService
