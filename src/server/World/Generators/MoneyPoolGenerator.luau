local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Build = require(script.Parent.Parent.Build)

local BRICK = Vector3.new(5.4, 1.7, 3) -- one "chunk": a strapped brick of bundles
local LAYERS = 6
local BAND = Color3.fromRGB(236, 229, 202)
local GREENS = { Color3.fromRGB(108, 153, 96), Color3.fromRGB(121, 168, 104), Color3.fromRGB(97, 140, 88) }

local MoneyPoolGenerator = {}

-- Builds the visual pile: ~110 anchored, non-colliding chunks stacked into a mound, plus loose bills.
-- The pile is only a picture of the balance. Chunks[1] is the first to disappear (top of the pile).
function MoneyPoolGenerator.Build(parent: Instance, origin: CFrame, seed: number)
	local model = Instance.new("Model")
	model.Name = "MoneyPool"
	local rng = Random.new(seed * 7919)
	local radius = GameConfig.Vault.PoolRadius
	local stepX, stepZ = BRICK.X + 0.6, BRICK.Z + 0.4

	local layers = {}
	for layer = 0, LAYERS - 1 do
		local shrink = 1 - layer / (LAYERS + 0.5)
		local a, b = radius.X * shrink, radius.Y * shrink
		local list = {}
		for gx = -a + stepX / 2, a, stepX do
			for gz = -b + stepZ / 2, b, stepZ do
				local x, z = gx + rng:NextNumber(-0.6, 0.6), gz + rng:NextNumber(-0.4, 0.4)
				if (x / a) ^ 2 + (z / b) ^ 2 <= 1 then
					local size = Vector3.new(BRICK.X * rng:NextNumber(0.88, 1.1), BRICK.Y, BRICK.Z * rng:NextNumber(0.88, 1.1))
					-- Small height and tilt jitter keeps faces from being coplanar (no z-fighting) and looks hand-stacked.
					local cframe = origin
						* CFrame.new(x, (layer + 0.5) * BRICK.Y + rng:NextNumber(-0.06, 0.06), z)
						* CFrame.Angles(math.rad(rng:NextNumber(-2.5, 2.5)), math.rad(rng:NextNumber(-12, 12)), math.rad(rng:NextNumber(-2.5, 2.5)))
					local brick = Build.Part(model, "Cash", size, cframe, GREENS[rng:NextInteger(1, #GREENS)], Enum.Material.Fabric, Build.DECOR, "Money")
					local band = Build.Part(model, "Band", Vector3.new(size.X * 0.16, size.Y + 0.05, size.Z + 0.05), cframe, BAND, Enum.Material.SmoothPlastic, Build.DECOR)
					table.insert(list, { Brick = brick, Band = band, Size = size })
				end
			end
		end
		layers[layer + 1] = list
	end

	-- Depletion order: top layer first, random within a layer.
	local chunks = {}
	for layer = LAYERS, 1, -1 do
		local list = layers[layer]
		for i = #list, 2, -1 do
			local j = rng:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
		table.move(list, 1, #list, #chunks + 1, chunks)
	end

	-- Loose bills scattered around the rim. Each hides once the pile drops below its threshold.
	local loose = {}
	for i = 1, 26 do
		local angle, reach = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.9, 1.18)
		local cframe = origin
			* CFrame.new(math.cos(angle) * radius.X * reach, 0.06 + i * 0.002, math.sin(angle) * radius.Y * reach)
			* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		local bill = Build.Part(model, "LooseBill", Vector3.new(2.2, 0.06, 1), cframe, GREENS[rng:NextInteger(1, #GREENS)], Enum.Material.Fabric, Build.DECOR, "Money")
		loose[i] = { Part = bill, Threshold = rng:NextNumber(0.03, 0.85) }
	end

	-- Collectible spawn points: two staggered rows on the arc that faces the shredder and the door.
	local spawnPoints = {}
	for i = 0, 15 do
		local angle = math.rad(-50 + i * 14)
		local reach = 1.1 + (i % 2) * 0.14
		spawnPoints[i + 1] = origin
			* CFrame.new(math.cos(angle) * radius.X * reach, 0, math.sin(angle) * radius.Y * reach)
			* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	end

	model.Parent = parent
	return { Model = model, Chunks = chunks, Loose = loose, SpawnPoints = spawnPoints }
end

return MoneyPoolGenerator
