local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PowerUpConfig = require(Shared.Config.PowerUpConfig)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local OPEN, CLOSED = Color3.fromRGB(80, 255, 140), Color3.fromRGB(255, 60, 60)
local HOTKEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }

-- Client-side glue for interactions: terminal prompts open panels, number keys fire power-ups,
-- and the laser gate of your own vault is made passable (for you only).
local InteractionController = {}

local controllers

-- Collision is changed locally only. The server keeps every gate solid and validates ownership on
-- every interaction anyway, so getting through someone else's gate would gain nothing.
local function updateGate(gate: BasePart)
	local mine = gate:GetAttribute("OwnerUserId") == player.UserId
	gate.CanCollide = not mine
	for _, beam in gate:GetChildren() do
		if beam:IsA("BasePart") then
			beam.Color = if mine then OPEN else CLOSED
			beam.Transparency = if mine then 0.8 else 0.15
		end
	end
end

local function watchGate(gate: Instance)
	if not gate:IsA("BasePart") then
		return
	end
	updateGate(gate)
	gate:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		updateGate(gate)
	end)
	gate.ChildAdded:Connect(function() -- beams can stream in after the gate itself
		updateGate(gate)
	end)
end

function InteractionController.Init(loaded)
	controllers = loaded
end

function InteractionController.Start()
	for _, gate in CollectionService:GetTagged("VaultGate") do
		watchGate(gate)
	end
	CollectionService:GetInstanceAddedSignal("VaultGate"):Connect(watchGate)

	-- Terminals carry a "Panel" attribute naming the menu they open.
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		local panel = prompt:GetAttribute("Panel")
		local vault = prompt:FindFirstAncestorOfClass("Model")
		if who == player and typeof(panel) == "string" and vault and vault:GetAttribute("OwnerUserId") == player.UserId then
			controllers.UIController.OpenPanel(panel)
		end
	end)

	-- Keys 1-4 trigger the power-ups in HUD order. The server decides whether anything happens.
	for index, id in PowerUpConfig.Order do
		if HOTKEYS[index] then
			ContextActionService:BindAction("PowerUp" .. index, function(_, inputState: Enum.UserInputState)
				if inputState == Enum.UserInputState.Begin then
					Remotes.Get("ActivatePowerUp"):FireServer(id)
				end
				return Enum.ContextActionResult.Pass
			end, false, HOTKEYS[index])
		end
	end
end

return InteractionController
