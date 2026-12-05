local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Build = require(script.Parent.Parent.Build)

local V = GameConfig.Vault
local CONCRETE = Color3.fromRGB(72, 74, 78)
local STEEL = Color3.fromRGB(96, 101, 110)
local LAMP = Color3.fromRGB(235, 244, 255)

local shellWidth = V.Width + 2 * V.WallThickness
local pitch = shellWidth + V.Spacing
local perSide = math.ceil(GameConfig.MaxPlots / 2)

local EnvironmentGenerator = {}

-- Floor-centre CFrame of a plot. A plot's local +Z always points at the corridor.
function EnvironmentGenerator.GetPlotCFrame(index: number): CFrame
	local column = (index - 1) % perSide
	local side = if index <= perSide then -1 else 1
	local x = (column - (perSide - 1) / 2) * pitch
	local z = side * (V.CorridorWidth / 2 + V.WallThickness + V.Depth / 2)
	local cframe = GameConfig.WorldOrigin * CFrame.new(x, 0, z)
	return if side == 1 then cframe * CFrame.Angles(0, math.pi, 0) else cframe
end

function EnvironmentGenerator.ConfigureLighting()
	Lighting.ClockTime = 0
	Lighting.Brightness = 0.5
	Lighting.Ambient = Color3.fromRGB(52, 56, 64)
	Lighting.OutdoorAmbient = Color3.fromRGB(40, 44, 52)
	Lighting.EnvironmentDiffuseScale = 0.2
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.ExposureCompensation = 0.2
	Lighting.GlobalShadows = true
	local function effect(className: string, props: { [string]: any })
		local instance = Lighting:FindFirstChildOfClass(className) or (Instance.new :: any)(className)
		for key, value in props do
			instance[key] = value
		end
		instance.Parent = Lighting
	end
	effect("Atmosphere", { Density = 0.25, Offset = 0, Color = Color3.fromRGB(70, 76, 86), Decay = Color3.fromRGB(40, 44, 52), Glare = 0, Haze = 1 })
	effect("BloomEffect", { Intensity = 0.55, Size = 22, Threshold = 1.3 })
	effect("ColorCorrectionEffect", { Contrast = 0.1, Saturation = -0.08, TintColor = Color3.fromRGB(235, 242, 255) })
end

-- Builds the shared corridor, lobby spawn and the two leaderboard boards.
function EnvironmentGenerator.Build(parent: Instance)
	local origin = GameConfig.WorldOrigin
	local model = Instance.new("Model")
	model.Name = "Corridor"
	local length = perSide * pitch
	local cw, ch, t = V.CorridorWidth, V.CorridorHeight, V.WallThickness

	Build.Part(model, "Floor", Vector3.new(length, 2, cw), origin * CFrame.new(0, -1, 0), CONCRETE, Enum.Material.Concrete)
	Build.Part(model, "Ceiling", Vector3.new(length, 2, cw), origin * CFrame.new(0, ch + 1, 0), CONCRETE, Enum.Material.Concrete)
	Build.Part(model, "Stripe", Vector3.new(length - 8, 0.06, 0.8), origin * CFrame.new(0, 0.03, 0), Color3.fromRGB(240, 190, 20), Enum.Material.SmoothPlastic, Build.DECOR)
	for _, side in { -1, 1 } do
		Build.Part(model, "EndWall", Vector3.new(t, ch, cw + 2 * t), origin * CFrame.new(side * (length / 2 + t / 2), ch / 2, 0), STEEL, Enum.Material.Metal)
		-- Pillars close the gaps between neighbouring vault shells.
		for gap = 0, perSide do
			Build.Part(model, "Pillar", Vector3.new(V.Spacing, V.Height, t), origin * CFrame.new(-length / 2 + gap * pitch, V.Height / 2, side * (cw / 2 + t / 2)), STEEL, Enum.Material.Metal)
		end
	end
	for x = -length / 2 + pitch / 4, length / 2, pitch / 2 do
		local fixture = Build.Part(model, "Light", Vector3.new(6, 0.4, 2), origin * CFrame.new(x, ch - 0.2, 0), LAMP, Enum.Material.Neon, Build.DECOR)
		Build.Light(fixture, "SurfaceLight", LAMP, 1.2, 36, { Face = Enum.NormalId.Bottom, Angle = 150 })
	end

	local lobby = Instance.new("SpawnLocation")
	lobby.Name = "LobbySpawn"
	lobby.Anchored = true
	lobby.CanCollide = false
	lobby.Transparency = 1
	lobby.Duration = 0
	lobby.Size = Vector3.new(10, 1, 10)
	lobby.CFrame = origin * CFrame.new(0, 0.5, 0)
	lobby.Parent = model

	-- Global leaderboards on the two end walls, facing down the corridor.
	local boards = {}
	for _, def in { { Key = "Lifetime", Title = "MOST MONEY SHREDDED", Side = -1 }, { Key = "Rebirths", Title = "MOST REBIRTHS", Side = 1 } } do
		local cframe = origin * CFrame.new(def.Side * (length / 2 - 0.4), 9.5, 0) * CFrame.Angles(0, def.Side * math.pi / 2, 0)
		local board = Build.Part(model, def.Key .. "Board", Vector3.new(20, 13, 0.4), cframe, Color3.fromRGB(14, 17, 22), Enum.Material.SmoothPlastic, Build.DECOR)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		local title = Instance.new("TextLabel")
		title.Size = UDim2.fromScale(1, 0.16)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(255, 205, 80)
		title.Text = def.Title
		title.Parent = gui
		local body = Instance.new("TextLabel")
		body.Position = UDim2.fromScale(0.04, 0.19)
		body.Size = UDim2.fromScale(0.92, 0.78)
		body.BackgroundTransparency = 1
		body.Font = Enum.Font.RobotoMono
		body.TextSize = 32
		body.TextColor3 = Color3.fromRGB(230, 236, 242)
		body.TextXAlignment = Enum.TextXAlignment.Left
		body.TextYAlignment = Enum.TextYAlignment.Top
		body.Text = "Loading..."
		body.Parent = gui
		gui.Parent = board
		boards[def.Key] = body
	end

	model.Parent = parent
	return { LobbyCFrame = origin * CFrame.new(0, 4, 0), Boards = boards }
end

return EnvironmentGenerator
