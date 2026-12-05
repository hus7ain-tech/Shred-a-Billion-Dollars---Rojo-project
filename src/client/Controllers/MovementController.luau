local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local M = GameConfig.Movement

-- Sprint input and stamina. The client only tells the server whether it wants to sprint; the server
-- computes the actual walk speed. Stamina is movement feel, not economy, so it lives on the client.
local MovementController = {}

local wantSprint = false
local sprinting = false
local stamina = 1 -- 0..1

function MovementController.IsSprinting(): boolean
	return sprinting
end

function MovementController.GetStamina(): number
	return stamina
end

function MovementController.Start()
	local remote = Remotes.Get("SetSprinting")

	-- Keyboard: hold Left Shift. Touch button and gamepad L3: toggle.
	ContextActionService:BindAction("Sprint", function(_, inputState: Enum.UserInputState, input: InputObject)
		local toggle = input.UserInputType == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonL3
		if inputState == Enum.UserInputState.Begin then
			wantSprint = if toggle then not wantSprint else true
		elseif inputState == Enum.UserInputState.End and not toggle then
			wantSprint = false
		end
		return Enum.ContextActionResult.Pass
	end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("Sprint", "Sprint")

	RunService.Heartbeat:Connect(function(dt: number)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
		local duration = M.StaminaSeconds + (player:GetAttribute("Upg_SprintSpeed") or 0) * M.StaminaPerLevel
		if sprinting and moving then
			stamina = math.max(0, stamina - dt / duration)
			if stamina <= 0 then
				wantSprint = false -- out of breath: press sprint again once some stamina is back
			end
		else
			stamina = math.min(1, stamina + dt / M.StaminaRegenSeconds)
		end
		local shouldSprint = wantSprint and stamina > 0
		if shouldSprint ~= sprinting then
			sprinting = shouldSprint
			remote:FireServer(sprinting)
		end
	end)
end

return MovementController
