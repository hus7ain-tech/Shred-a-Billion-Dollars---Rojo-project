local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer

-- Interface and feedback sounds (2D). Machine sounds are 3D Sound objects on each shredder,
-- started and stopped by the server.
local AudioController = {}

local sounds: { [string]: Sound } = {}

-- Notification kind -> key in GameConfig.Sounds.
local KIND_TO_SOUND = {
	Collected = "Pickup", Fed = "Feed", UpgradePurchased = "Purchase", Restocked = "Purchase",
	Error = "Error", BagFull = "Error",
	Milestone = "Milestone", RebirthAvailable = "Milestone", VaultCleared = "Milestone",
	Rebirth = "Rebirth", PowerUp = "PowerUp", PowerUpExpired = "PowerUpEnd",
	EventStarted = "Event", Rare = "Event",
}

function AudioController.Play(key: string, pitch: number?)
	local sound = sounds[key]
	if sound then
		sound.PlaybackSpeed = pitch or 1
		sound:Play()
	end
end

function AudioController.Start()
	for key, id in GameConfig.Sounds do
		if id ~= "" and string.sub(key, 1, 8) ~= "Shredder" then
			local sound = Instance.new("Sound")
			sound.Name = key
			sound.SoundId = id
			sound.Volume = 0.5
			sound.Parent = SoundService
			sounds[key] = sound
		end
	end
	Remotes.Get("Notify").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		local key = KIND_TO_SOUND[payload.Kind]
		if key == "Pickup" then
			-- Pitch climbs as the bag fills: a small cue that the load is nearly complete.
			local fill = (player:GetAttribute("Carrying") or 0) / math.max(player:GetAttribute("Capacity") or 1, 1)
			AudioController.Play(key, 0.9 + math.clamp(fill, 0, 1) * 0.6)
		elseif key then
			AudioController.Play(key)
		end
	end)
end

return AudioController
