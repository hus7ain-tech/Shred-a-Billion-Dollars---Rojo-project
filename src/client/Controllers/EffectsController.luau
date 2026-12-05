local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PowerUpConfig = require(Shared.Config.PowerUpConfig)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local GREEN = Color3.fromRGB(121, 168, 104)
local GOLD = Color3.fromRGB(255, 205, 70)
local BUNDLE_SIZE = Vector3.new(1.6, 0.5, 0.9)

-- Purely visual, client-only effects. Nothing here changes gameplay state.
local EffectsController = {}

local rng = Random.new()
local blades: { [BasePart]: { Machine: Instance?, Dir: number } } = {}
local bundlePool: { Part } = {}
local highlight: Highlight? = nil
local rain: Attachment? = nil
local baseAmbient: Color3? = nil
local baseTint: Color3? = nil

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

---------------------------------------------------------------------------------------------------
-- Shredder blades: spun locally every frame while the machine's Active attribute is set.
---------------------------------------------------------------------------------------------------
local function trackBlade(blade: Instance)
	if blade:IsA("BasePart") then
		blades[blade] = { Machine = blade:FindFirstAncestor("Shredder"), Dir = blade:GetAttribute("Dir") or 1 }
	end
end

local function spinBlades(dt: number)
	for blade, info in blades do
		local machine = info.Machine
		if machine and machine:GetAttribute("Active") then
			blade.CFrame *= CFrame.Angles(info.Dir * (machine:GetAttribute("Speed") or 4) * dt, 0, 0)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Flying bundles: pickups fly to the player, fed cash flies into the hopper. Parts are pooled.
---------------------------------------------------------------------------------------------------
local function fly(from: Vector3, to: Vector3, color: Color3, count: number)
	for i = 1, count do
		task.delay((i - 1) * 0.05, function()
			local part = table.remove(bundlePool)
			if not part then
				part = Instance.new("Part")
				part.Anchored = true
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
				part.CastShadow = false
				part.Material = Enum.Material.Fabric
			end
			part.Size = BUNDLE_SIZE
			part.Color = color
			part.CFrame = CFrame.new(from + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0, 1), rng:NextNumber(-1, 1)))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			part.Parent = Workspace -- created by a LocalScript, so it exists on this client only
			local tween = TweenService:Create(part, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = to, Size = BUNDLE_SIZE * 0.35 })
			tween.Completed:Once(function()
				part.Parent = nil
				table.insert(bundlePool, part)
			end)
			tween:Play()
		end)
	end
end

local function rebirthBurst()
	local correction = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if correction then
		correction.Brightness = 0.7
		TweenService:Create(correction, TweenInfo.new(1.2), { Brightness = 0 }):Play()
	end
	local root = rootPart()
	if root then
		local burst = Instance.new("ParticleEmitter")
		burst.Rate = 0
		burst.Lifetime = NumberRange.new(1, 1.8)
		burst.Speed = NumberRange.new(14, 26)
		burst.SpreadAngle = Vector2.new(180, 180)
		burst.Size = NumberSequence.new(0.5, 0)
		burst.Color = ColorSequence.new(GOLD)
		burst.LightEmission = 0.8
		burst.Parent = root
		burst:Emit(90)
		task.delay(2.5, function()
			burst:Destroy()
		end)
	end
end

-- Outline on your own character in the colour of whichever power-up is running.
local function updateAura()
	local now = Workspace:GetServerTimeNow()
	local color: Color3? = nil
	for _, id in PowerUpConfig.Order do
		if (player:GetAttribute("PU_" .. id .. "_Until") or 0) > now then
			color = PowerUpConfig.PowerUps[id].Color
			break
		end
	end
	local character = player.Character
	if color and character then
		local current = highlight
		if not current or current.Parent ~= character then
			if current then
				current:Destroy()
			end
			current = Instance.new("Highlight")
			current.FillTransparency = 1
			current.DepthMode = Enum.HighlightDepthMode.Occluded
			current.Parent = character
			highlight = current
		end
		current.OutlineColor = color
	elseif highlight then
		highlight:Destroy()
		highlight = nil
	end
end

-- Event ambience, local only: blackout darkens the ambient light, golden hour warms the grade, money
-- rain drops bills around you. The server handles the gameplay side of every event.
local function applyEvent()
	local id = Workspace:GetAttribute("EventId")
	local correction = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	baseAmbient = baseAmbient or Lighting.Ambient
	if correction then
		baseTint = baseTint or correction.TintColor
	end
	local ambient, tint = baseAmbient, baseTint
	if id == "Blackout" then
		ambient, tint = Color3.fromRGB(8, 9, 14), Color3.fromRGB(170, 185, 255)
	elseif id == "GoldenHour" then
		tint = Color3.fromRGB(255, 226, 170)
	end
	TweenService:Create(Lighting, TweenInfo.new(1.5), { Ambient = ambient }):Play()
	if correction and tint then
		TweenService:Create(correction, TweenInfo.new(1.5), { TintColor = tint }):Play()
	end

	if rain then
		rain:Destroy()
		rain = nil
	end
	local root = rootPart()
	if id == "MoneyRain" and root then
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(0, 16, 0)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 30
		emitter.Lifetime = NumberRange.new(2.2, 3)
		emitter.Speed = NumberRange.new(6, 10)
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Size = NumberSequence.new(0.5)
		emitter.Color = ColorSequence.new(GREEN)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-180, 180)
		emitter.Parent = attachment
		attachment.Parent = root
		rain = attachment
	end
end

function EffectsController.Start()
	-- Tag signals keep this correct when parts stream in and out.
	for _, blade in CollectionService:GetTagged("ShredderBlade") do
		trackBlade(blade)
	end
	CollectionService:GetInstanceAddedSignal("ShredderBlade"):Connect(trackBlade)
	CollectionService:GetInstanceRemovedSignal("ShredderBlade"):Connect(function(blade)
		blades[blade] = nil
	end)
	RunService.RenderStepped:Connect(spinBlades)

	Remotes.Get("Notify").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		local root = rootPart()
		if payload.Kind == "Collected" and root and typeof(payload.Position) == "Vector3" then
			fly(payload.Position, root.Position, if payload.Golden then GOLD else GREEN, 3)
		elseif payload.Kind == "Fed" and root and typeof(payload.Target) == "Vector3" then
			fly(root.Position, payload.Target, GREEN, 8)
		elseif payload.Kind == "Rebirth" then
			rebirthBurst()
		end
	end)

	Workspace:GetAttributeChangedSignal("EventId"):Connect(applyEvent)
	player.CharacterAdded:Connect(function()
		task.wait(1)
		applyEvent() -- re-attaches money rain to the new character
	end)
	applyEvent()

	task.spawn(function()
		while true do
			updateAura()
			task.wait(0.25)
		end
	end)
end

return EffectsController
