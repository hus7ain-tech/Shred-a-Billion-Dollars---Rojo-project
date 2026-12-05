local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Build = require(script.Parent.Parent.Build)

local METAL = Enum.Material.Metal
local BODY = Color3.fromRGB(88, 94, 104)
local DARK = Color3.fromRGB(36, 39, 45)
local BLADE = Color3.fromRGB(190, 196, 205)
local ACCENT = Color3.fromRGB(240, 190, 20)
local GLOW = Color3.fromRGB(255, 200, 60)
local DECOR = Build.DECOR
local HIDDEN = { Transparency = 1, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false }

local ShredderGenerator = {}

-- Lightweight "shredded paper": particles only, never physical parts.
local function paperEmitter(parent: Instance, face: Enum.NormalId, rate: number, speed: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(0.7, 1.3)
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.SpreadAngle = Vector2.new(22, 22)
	emitter.Acceleration = Vector3.new(0, -26, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-260, 260)
	emitter.Size = NumberSequence.new(0.28, 0.18)
	emitter.Color = ColorSequence.new(Color3.fromRGB(133, 187, 101), Color3.fromRGB(226, 236, 214))
	emitter.LightEmission = 0.1
	emitter.EmissionDirection = face
	emitter.Parent = parent
	return emitter
end

-- Builds the modular machine. Machine-local -Z is the front (feed side); it is placed facing the money pool.
-- Components: housing, hopper, cutting rollers, motor, output chute, control panel, indicator lamps,
-- plus Tier2..Tier5 folders of extra parts that ApplyTier reveals as the Blades upgrade climbs.
function ShredderGenerator.Build(parent: Instance, origin: CFrame)
	local model = Instance.new("Model")
	model.Name = "Shredder"
	model:SetAttribute("Active", false) -- read by the client to spin blades
	model:SetAttribute("Speed", 4) -- blade speed in radians per second

	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end
	local function folder(name: string): Folder
		local instance = Instance.new("Folder")
		instance.Name = name
		instance.Parent = model
		return instance
	end
	local core = folder("Core")

	-- 1. Main housing and hopper
	Build.Part(core, "Foundation", Vector3.new(23, 1, 14), at(1, 0.5, 0.5), Color3.fromRGB(70, 72, 76), Enum.Material.Concrete)
	local housing = Build.Part(core, "Housing", Vector3.new(12, 5, 9), at(0, 3.5, 0.5), BODY, METAL, nil, "MachineBody")
	for _, side in { -1, 1 } do
		Build.Part(core, "Cheek", Vector3.new(1.5, 4, 9), at(side * 5.25, 8, 0.5), BODY, METAL, nil, "MachineBody")
		Build.Part(core, "HopperSide", Vector3.new(0.5, 3, 9), at(side * 5.75, 11.5, 0.5), BODY, METAL, nil, "MachineBody")
	end
	Build.Part(core, "ChamberBack", Vector3.new(9, 4, 1), at(0, 8, 4.5), BODY, METAL, nil, "MachineBody")
	Build.Part(core, "HopperBack", Vector3.new(12, 3, 0.5), at(0, 11.5, 4.75), BODY, METAL, nil, "MachineBody")
	Build.Part(core, "HopperLip", Vector3.new(12, 1.2, 0.5), at(0, 10.6, -3.75), ACCENT, METAL, nil, "MachineAccent")
	for bar = -2, 2 do -- open-fronted cutting chamber behind a safety grille, so the blades are visible
		Build.Part(core, "Guard", Vector3.new(0.3, 4, 0.3), at(bar * 1.8, 8, -3.8), DARK, METAL, DECOR)
	end
	local mouth = Build.Part(core, "HopperMouth", Vector3.new(8, 0.4, 6), at(0, 10.2, 0.5), DARK, METAL, HIDDEN)

	-- 2. Cutting rollers. Each blade plate is centred on its roller axis, so the client can spin it in place.
	local function roller(container: Instance, y: number, z: number, diameter: number, dir: number, phase: number)
		local cframe = at(0, y, z)
		Build.Cylinder(container, "Roller", 8.8, diameter, cframe, DARK, METAL, DECOR)
		for blade = 0, 1 do
			local plate = Build.Part(container, "Blade", Vector3.new(8.4, 0.4, diameter + 0.7), cframe * CFrame.Angles(math.rad(phase + blade * 90), 0, 0), BLADE, METAL, DECOR)
			plate:SetAttribute("Dir", dir)
			CollectionService:AddTag(plate, "ShredderBlade")
		end
	end
	roller(core, 8, -0.9, 2.5, 1, 0)
	roller(core, 8, 1.9, 2.5, -1, 45)

	-- 3. Feed conveyor from floor level up to the hopper, with the feed prompt at its base
	local beltStart, beltEnd = at(0, 1.4, -16).Position, at(0, 10.9, -4.2).Position
	local beltCFrame = CFrame.lookAt((beltStart + beltEnd) / 2, beltEnd)
	local beltLength = (beltEnd - beltStart).Magnitude
	Build.Part(core, "Belt", Vector3.new(4.4, 0.4, beltLength), beltCFrame, DARK, Enum.Material.Fabric, { CanCollide = false })
	for _, side in { -1, 1 } do
		Build.Part(core, "BeltRail", Vector3.new(0.3, 1.1, beltLength), beltCFrame * CFrame.new(side * 2.35, 0.35, 0), ACCENT, METAL, DECOR, "MachineAccent")
		Build.Part(core, "BeltLeg", Vector3.new(0.5, 5.4, 0.5), at(side * 2.3, 2.7, -10.5), DARK, METAL, DECOR)
	end
	Build.Part(core, "FeedTable", Vector3.new(6, 1.2, 3), at(0, 0.6, -16.6), BODY, METAL, nil, "MachineBody")
	local feedPoint = Build.Part(core, "FeedPoint", Vector3.new(1, 1, 1), at(0, 3.2, -17), DARK, Enum.Material.SmoothPlastic, HIDDEN)
	local feedPrompt = Build.Prompt(feedPoint, "Feed cash", "Shredder", 0.8, GameConfig.Interaction.FeedDistance)

	-- 4. Motor assembly
	local motor = at(8.6, 3.3, 1)
	Build.Part(core, "MotorBase", Vector3.new(4.6, 0.6, 4.2), at(8.6, 1.3, 1), DARK, METAL)
	Build.Cylinder(core, "Motor", 4, 3.4, motor, ACCENT, METAL, nil, "MachineAccent")
	for fin = -1, 2 do
		Build.Cylinder(core, "MotorFin", 0.25, 3.9, motor * CFrame.new(fin * 0.8 - 0.4, 0, 0), DARK, METAL, DECOR)
	end
	Build.Part(core, "DriveGuard", Vector3.new(0.9, 6.2, 2.6), at(6.45, 5.6, 1), ACCENT, METAL, DECOR, "MachineAccent")

	-- 5. Output chute and shred bin
	local chuteStart, chuteEnd = at(0, 4.6, 5).Position, at(0, 2.4, 9.2).Position
	Build.Part(core, "Chute", Vector3.new(6, 0.4, (chuteEnd - chuteStart).Magnitude), CFrame.lookAt((chuteStart + chuteEnd) / 2, chuteEnd), DARK, METAL, DECOR)
	Build.Part(core, "Bin", Vector3.new(7.4, 2.2, 4.2), at(0, 1.1, 10.4), BODY, METAL, nil, "MachineBody")
	Build.Part(core, "Shreds", Vector3.new(6.8, 0.7, 3.6), at(0, 2.4, 10.4), Color3.fromRGB(196, 214, 188), Enum.Material.Fabric, DECOR)
	local nozzle = Build.Part(core, "Nozzle", Vector3.new(5, 0.4, 0.4), CFrame.lookAt(chuteStart, chuteEnd), DARK, METAL, HIDDEN)
	local emitters = { paperEmitter(nozzle, Enum.NormalId.Front, 60, 12), paperEmitter(mouth, Enum.NormalId.Top, 14, 9) }

	-- 6. Control panel (text is written by ShredderService)
	Build.Part(core, "PanelPost", Vector3.new(1, 4, 1), at(-8.5, 2, -7.5), DARK, METAL)
	local screen = Build.Part(core, "PanelScreen", Vector3.new(5.4, 3.4, 0.3), at(-8.5, 5.4, -7.6) * CFrame.Angles(math.rad(15), 0, 0), Color3.fromRGB(8, 12, 16), Enum.Material.SmoothPlastic, DECOR)
	local panelLabel = Build.Label(screen, Enum.NormalId.Front, "", Color3.fromRGB(120, 235, 150))
	panelLabel.Font = Enum.Font.RobotoMono

	-- 7. Warning indicators: ready (green), active (amber), overload (red)
	Build.Cylinder(core, "LampPole", 2.6, 0.4, at(5.25, 11.3, 4) * Build.UP, DARK, METAL, DECOR)
	local lamps = {}
	for i, def in { { "Ready", Color3.fromRGB(70, 230, 110) }, { "Active", Color3.fromRGB(255, 180, 40) }, { "Overload", Color3.fromRGB(255, 60, 60) } } do
		local lamp = Build.Cylinder(core, def[1] .. "Lamp", 0.9, 1.2, at(5.25, 12.2 + i * 0.95, 4) * Build.UP, def[2], Enum.Material.SmoothPlastic, DECOR)
		lamp:SetAttribute("OnColor", def[2])
		lamps[def[1]] = lamp
	end

	-- Machine audio (3D, toggled by the server). Skipped while the ids in GameConfig.Sounds are empty.
	local sounds = {}
	for _, key in { "ShredderLoop", "ShredderStart", "ShredderStop" } do
		local id = GameConfig.Sounds[key]
		if id and id ~= "" then
			local sound = Instance.new("Sound")
			sound.Name = key
			sound.SoundId = id
			sound.Looped = key == "ShredderLoop"
			sound.Volume = 0.6
			sound.RollOffMinDistance = 12
			sound.RollOffMaxDistance = 90
			sound.Parent = housing
			sounds[key] = sound
		end
	end

	-- Visual tiers: each folder is revealed once that tier is reached.
	local tiers = {}
	for tier = 2, 5 do
		tiers[tier] = folder("Tier" .. tier)
	end
	-- Tier 2: larger motor shroud and reinforcement bands.
	Build.Cylinder(tiers[2], "MotorShroud", 4.6, 4.4, motor, BODY, METAL, DECOR, "MachineBody")
	for _, y in { 2.2, 5 } do
		Build.Part(tiers[2], "Band", Vector3.new(12.5, 0.6, 9.5), at(0, y, 0.5), DARK, METAL, DECOR)
	end
	-- Tier 3: second cutting stage above the first, taller hopper.
	roller(tiers[3], 10.6, -0.6, 1.8, -1, 20)
	roller(tiers[3], 10.6, 1.6, 1.8, 1, 65)
	Build.Part(tiers[3], "HopperExtension", Vector3.new(12, 1.6, 0.5), at(0, 13.8, 4.75), BODY, METAL, DECOR, "MachineBody")
	-- Tier 4: light strips and a work light.
	for _, side in { -1, 1 } do
		Build.Part(tiers[4], "LightStrip", Vector3.new(0.3, 5, 0.3), at(side * 6.1, 3.5, -4.1), GLOW, Enum.Material.Neon, DECOR, "MachineGlow")
	end
	local workLight = Build.Part(tiers[4], "WorkLight", Vector3.new(4, 0.4, 0.4), at(0, 10.2, -4.1), GLOW, Enum.Material.Neon, DECOR, "MachineGlow")
	Build.Light(workLight, "PointLight", GLOW, 1.2, 18)
	-- Tier 5: exhaust stacks, armour plates and a glowing hopper crown.
	for _, side in { -1, 1 } do
		Build.Cylinder(tiers[5], "Exhaust", 9, 1.6, at(side * 4, 10.5, 5.9) * Build.UP, DARK, METAL, DECOR)
		Build.Part(tiers[5], "Armour", Vector3.new(0.6, 6.5, 10), at(side * 6.4, 5, 0.5), DARK, Enum.Material.DiamondPlate, DECOR)
		Build.Part(tiers[5], "Crown", Vector3.new(0.4, 0.4, 9.6), at(side * 6.1, 13.2, 0.5), GLOW, Enum.Material.Neon, DECOR, "MachineGlow")
	end

	model.Parent = parent
	local refs = {
		Model = model, Tiers = tiers, Lamps = lamps, Sounds = sounds, Emitters = emitters,
		PanelLabel = panelLabel, FeedPrompt = feedPrompt,
		FeedPosition = feedPoint.Position, HopperPosition = mouth.Position,
	}
	ShredderGenerator.ApplyTier(refs, 1)
	return refs
end

-- Shows the extra parts for every tier up to `tier` and hides the rest. Cosmetic only.
function ShredderGenerator.ApplyTier(refs, tier: number)
	for index, container in refs.Tiers do
		local visible = tier >= index
		for _, instance in container:GetDescendants() do
			if instance:IsA("BasePart") then
				instance.Transparency = if visible then 0 else 1
			elseif instance:IsA("Light") then
				instance.Enabled = visible
			end
		end
	end
end

return ShredderGenerator
