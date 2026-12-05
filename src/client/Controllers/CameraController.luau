local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local BASE_FOV = 70

-- Camera feel on top of the default third-person camera: a wider field of view while sprinting or in
-- a speed frenzy, and a very light shake next to your own running shredder.
local CameraController = {}

local controllers
local rng = Random.new()

local function ownShredder(): Instance?
	local index = player:GetAttribute("PlotIndex")
	local complex = Workspace:FindFirstChild("VaultComplex")
	local vault = complex and index and complex:FindFirstChild(string.format("Vault%02d", index))
	return vault and vault:FindFirstChild("Shredder")
end

function CameraController.Init(loaded)
	controllers = loaded
end

function CameraController.Start()
	RunService.RenderStepped:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local target = BASE_FOV
		if controllers.MovementController.IsSprinting() then
			target += 6
		end
		if (player:GetAttribute("PU_SpeedFrenzy_Until") or 0) > Workspace:GetServerTimeNow() then
			target += 12
		end
		camera.FieldOfView += (target - camera.FieldOfView) * math.min(1, dt * 8)

		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local shake = Vector3.zero
		local machine = ownShredder()
		local root = humanoid.RootPart
		if machine and root and machine:IsA("Model") and machine:GetAttribute("Active") then
			if (root.Position - machine:GetPivot().Position).Magnitude < 34 then
				shake = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0) * 0.035
			end
		end
		humanoid.CameraOffset = shake
	end)
end

return CameraController
