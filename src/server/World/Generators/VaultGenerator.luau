local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Build = require(script.Parent.Parent.Build)

local V = GameConfig.Vault
local METAL = Enum.Material.Metal
local STEEL = Color3.fromRGB(104, 110, 120)
local DARK = Color3.fromRGB(40, 43, 49)
local TRIM = Color3.fromRGB(66, 70, 78)
local HAZARD = Color3.fromRGB(240, 190, 20)
local SCREEN = Color3.fromRGB(10, 14, 18)
local LAMP = Color3.fromRGB(235, 244, 255)
local DECOR = Build.DECOR

local VaultGenerator = {}

-- Builds one private vault shell. `origin` is the floor centre; local +Z faces the corridor.
function VaultGenerator.Build(parent: Instance, index: number, origin: CFrame, accent: Color3)
	local model = Instance.new("Model")
	model.Name = string.format("Vault%02d", index)
	model:SetAttribute("OwnerUserId", 0)

	local W, D, H, T = V.Width, V.Depth, V.Height, V.WallThickness
	local dw, dh = V.DoorWidth / 2, V.DoorHeight
	local frontZ = D / 2 + T / 2
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end

	-- Shell
	Build.Part(model, "Floor", Vector3.new(W + 2 * T, 2, D + 2 * T), at(0, -1, 0), DARK, Enum.Material.DiamondPlate, nil, "Floor")
	Build.Part(model, "Ceiling", Vector3.new(W + 2 * T, 2, D + 2 * T), at(0, H + 1, 0), DARK, Enum.Material.Concrete)
	Build.Part(model, "BackWall", Vector3.new(W + 2 * T, H, T), at(0, H / 2, -D / 2 - T / 2), STEEL, METAL, nil, "Wall")
	for _, side in { -1, 1 } do
		Build.Part(model, "SideWall", Vector3.new(T, H, D), at(side * (W / 2 + T / 2), H / 2, 0), STEEL, METAL, nil, "Wall")
	end

	-- Front wall: doorway in the middle, an armoured-glass viewing window on each side.
	Build.Part(model, "Lintel", Vector3.new(W + 2 * T, H - dh, T), at(0, dh + (H - dh) / 2, frontZ), STEEL, METAL, nil, "Wall")
	local windowX, outerWidth = dw + 14, W / 2 + T - (dw + 21)
	for _, side in { -1, 1 } do
		Build.Part(model, "DoorPillar", Vector3.new(7, dh, T), at(side * (dw + 3.5), dh / 2, frontZ), STEEL, METAL, nil, "Wall")
		Build.Part(model, "OuterPillar", Vector3.new(outerWidth, dh, T), at(side * (dw + 21 + outerWidth / 2), dh / 2, frontZ), STEEL, METAL, nil, "Wall")
		Build.Part(model, "Sill", Vector3.new(14, 5, T), at(side * windowX, 2.5, frontZ), STEEL, METAL, nil, "Wall")
		Build.Part(model, "Header", Vector3.new(14, dh - 13, T), at(side * windowX, 13 + (dh - 13) / 2, frontZ), STEEL, METAL, nil, "Wall")
		Build.Part(model, "Glass", Vector3.new(14, 8, 0.6), at(side * windowX, 9, frontZ), Color3.fromRGB(160, 200, 215), Enum.Material.Glass, { Transparency = 0.6, CastShadow = false })
		for bar = -2, 2 do
			Build.Part(model, "Bar", Vector3.new(0.45, 8, 0.45), at(side * windowX + bar * 2.6, 9, frontZ + 0.7), TRIM, METAL, DECOR)
		end
		-- The accent-coloured door frame is what identifies a vault from the corridor.
		Build.Part(model, "FramePost", Vector3.new(1.6, dh + 1.6, T + 1.2), at(side * (dw + 0.8), (dh + 1.6) / 2, frontZ), accent, METAL)
	end
	Build.Part(model, "FrameTop", Vector3.new(2 * dw + 3.2, 1.6, T + 1.2), at(0, dh + 0.8, frontZ), accent, METAL)

	-- Laser gate. Solid on the server; the owner's client makes it passable locally (InteractionController).
	local gate = Build.Part(model, "LaserGate", Vector3.new(2 * dw, dh, 0.6), at(0, dh / 2, frontZ), Color3.new(1, 0, 0), Enum.Material.SmoothPlastic, { Transparency = 1, CastShadow = false })
	gate:SetAttribute("OwnerUserId", 0)
	for beam = 0, 5 do
		Build.Cylinder(gate, "Beam", 2 * dw, 0.22, at(0, 1.4 + beam * 2.6, frontZ), Color3.fromRGB(255, 60, 60), Enum.Material.Neon, DECOR)
	end
	CollectionService:AddTag(gate, "VaultGate")

	-- Round vault door, swung open just inside the doorway.
	local door = at(-dw - 1.5, 8.2, D / 2 - 8.6)
	Build.Cylinder(model, "VaultDoor", 2.4, 15.6, door, Color3.fromRGB(150, 156, 166), METAL)
	Build.Cylinder(model, "DoorWheel", 0.8, 5, door * CFrame.new(1.6, 0, 0), TRIM, METAL, DECOR)
	for spoke = 0, 2 do
		Build.Part(model, "DoorSpoke", Vector3.new(0.5, 6.4, 0.6), door * CFrame.new(2.1, 0, 0) * CFrame.Angles(math.rad(spoke * 60), 0, 0), accent, METAL, DECOR)
	end
	for bolt = 0, 7 do
		local angle = math.rad(bolt * 45)
		Build.Cylinder(model, "DoorBolt", 1, 1.1, door * CFrame.new(1.3, math.cos(angle) * 6.6, math.sin(angle) * 6.6), TRIM, METAL, DECOR)
	end

	-- Owner sign above the door, corridor side.
	local sign = Build.Part(model, "OwnerSign", Vector3.new(24, 2.2, 0.4), at(0, dh + 2.8, D / 2 + T + 0.25), SCREEN, Enum.Material.SmoothPlastic, DECOR)
	local signLabel = Build.Label(sign, Enum.NormalId.Back, string.format("VAULT %02d  -  VACANT", index), accent)

	-- Structure: columns, wall ribs and ceiling beams.
	for _, fx in { -0.375, -0.125, 0.125, 0.375 } do
		Build.Part(model, "Column", Vector3.new(2, H, 1.2), at(fx * W, H / 2, -D / 2 + 0.6), TRIM, METAL, DECOR, "Trim")
		Build.Part(model, "CeilingBeam", Vector3.new(W, 1.6, 2), at(0, H - 0.8, fx * D), TRIM, METAL, DECOR, "Trim")
	end
	for _, side in { -1, 1 } do
		for _, fz in { -0.3125, 0, 0.3125 } do
			Build.Part(model, "Column", Vector3.new(1.2, H, 2), at(side * (W / 2 - 0.6), H / 2, fz * D), TRIM, METAL, DECOR, "Trim")
		end
		for _, y in { 9, 18 } do
			Build.Part(model, "WallRib", Vector3.new(0.5, 0.8, D), at(side * (W / 2 - 0.25), y, 0), TRIM, METAL, DECOR, "Trim")
		end
	end

	-- Industrial lighting: six ceiling fixtures, only the centre pair cast shadows.
	for _, fx in { -0.3, 0, 0.3 } do
		for _, fz in { -0.22, 0.22 } do
			local fixture = Build.Part(model, "Light", Vector3.new(8, 0.4, 2.2), at(fx * W, H - 1.9, fz * D), LAMP, Enum.Material.Neon, DECOR, "Light")
			Build.Light(fixture, "SurfaceLight", LAMP, V.LightBrightness, 46, { Face = Enum.NormalId.Bottom, Angle = 150, Shadows = fx == 0 })
		end
	end

	-- Ventilation, pipework, security cameras.
	for _, side in { -1, 1 } do
		local vent = at(side * W * 0.25, H - 5, -D / 2 + 0.5)
		Build.Part(model, "Vent", Vector3.new(9, 3.2, 1), vent, DARK, METAL, DECOR)
		for slat = -1, 1 do
			Build.Part(model, "VentSlat", Vector3.new(8.4, 0.3, 0.3), vent * CFrame.new(0, slat * 0.9, 0.55), TRIM, METAL, DECOR)
		end
		local cameraPosition = at(side * (W / 2 - 2.5), H - 3, -D / 2 + 2.5).Position
		local look = CFrame.lookAt(cameraPosition, at(0, 3, 0).Position)
		Build.Part(model, "Camera", Vector3.new(1.4, 1.2, 2.8), look, DARK, METAL, DECOR)
		Build.Part(model, "CameraLed", Vector3.new(0.3, 0.3, 0.2), look * CFrame.new(0.4, 0.3, -1.45), Color3.fromRGB(255, 40, 40), Enum.Material.Neon, DECOR)
	end
	for i, y in { H - 7, H - 5 } do
		Build.Cylinder(model, "Pipe", D, 1.3 - i * 0.3, at(-W / 2 + 1.4, y, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(120, 80, 60), METAL, DECOR)
	end

	-- Signs. The pile counter is live: MoneyPoolService writes the pile balance into it.
	local danger = Build.Part(model, "DangerSign", Vector3.new(12, 5, 0.3), at(W / 2 - 0.4, 13, V.ShredderOffset.Z) * CFrame.Angles(0, math.pi / 2, 0), HAZARD, Enum.Material.SmoothPlastic, DECOR)
	Build.Label(danger, Enum.NormalId.Front, "DANGER\nROTATING BLADES", Color3.new(0, 0, 0))
	local counter = Build.Part(model, "PileCounter", Vector3.new(22, 4.4, 0.3), at(V.PoolOffset.X, 19, -D / 2 + 1.5), SCREEN, Enum.Material.SmoothPlastic, DECOR)
	local pileLabel = Build.Label(counter, Enum.NormalId.Back, "", Color3.fromRGB(110, 230, 130))

	-- Floor markings: green collection zone around the pool, hazard box around the shredder.
	local function outline(center: Vector3, sizeX: number, sizeZ: number, color: Color3)
		for _, side in { -1, 1 } do
			Build.Part(model, "Marking", Vector3.new(sizeX, 0.06, 0.7), at(center.X, 0.03, center.Z + side * sizeZ / 2), color, Enum.Material.SmoothPlastic, DECOR)
			Build.Part(model, "Marking", Vector3.new(0.7, 0.06, sizeZ), at(center.X + side * sizeX / 2, 0.03, center.Z), color, Enum.Material.SmoothPlastic, DECOR)
		end
	end
	outline(V.PoolOffset, V.PoolRadius.X * 2 + 9, V.PoolRadius.Y * 2 + 9, Color3.fromRGB(90, 200, 110))
	outline(V.ShredderOffset + Vector3.new(-2, 0, 0), 30, 24, HAZARD)

	-- Drifting dust for atmosphere (one low-rate emitter per vault).
	local dust = Build.Part(model, "Dust", Vector3.new(W - 12, 1, D - 12), at(0, H - 8, 0), DARK, Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false })
	local motes = Instance.new("ParticleEmitter")
	motes.Rate = 6
	motes.Lifetime = NumberRange.new(8, 12)
	motes.Speed = NumberRange.new(0.4, 1)
	motes.Size = NumberSequence.new(0.12)
	motes.Transparency = NumberSequence.new(0.65)
	motes.LightEmission = 0.4
	motes.EmissionDirection = Enum.NormalId.Bottom
	motes.SpreadAngle = Vector2.new(40, 40)
	motes.Parent = dust

	-- Terminals on the inside of the front wall. The client opens the matching panel when a prompt fires.
	local function terminal(name: string, x: number, title: string, color: Color3, panel: string)
		Build.Part(model, name .. "Base", Vector3.new(3.2, 3.6, 1.8), at(x, 1.8, D / 2 - 1.6), DARK, METAL)
		local screen = Build.Part(model, name .. "Screen", Vector3.new(3.8, 2.6, 0.3), at(x, 4.9, D / 2 - 1.9) * CFrame.Angles(math.rad(18), 0, 0), SCREEN, Enum.Material.SmoothPlastic, DECOR)
		Build.Label(screen, Enum.NormalId.Front, title, color)
		Build.Light(screen, "PointLight", color, 0.6, 8)
		local prompt = Build.Prompt(screen, "Open", title, 0, GameConfig.Interaction.TerminalDistance)
		prompt:SetAttribute("Panel", panel)
	end
	terminal("Upgrade", dw + 4, "UPGRADES", Color3.fromRGB(110, 220, 130), "Upgrades")
	terminal("Customize", dw + 25, "CUSTOMIZE", Color3.fromRGB(200, 130, 255), "Customize")
	terminal("Rebirth", -(dw + 18), "REBIRTH", Color3.fromRGB(255, 205, 80), "Rebirth")

	model.Parent = parent
	return {
		Index = index, Model = model, Origin = origin, Accent = accent,
		SpawnCFrame = at(0, 4, D / 2 - 9),
		Gate = gate, SignLabel = signLabel, PileLabel = pileLabel,
	}
end

return VaultGenerator
