local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Client -> server requests carry only an id or a boolean. The server decides every amount, cost and reward.
local NAMES = { "PurchaseUpgrade", "ActivatePowerUp", "RequestRebirth", "SetSprinting", "CosmeticAction", "Notify" }

local Remotes = {}
local folder: Instance

if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

function Remotes.Get(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

-- Server -> one client. `kind` routes sounds and effects; `text` (optional) is shown as a toast.
function Remotes.Notify(player: Player, kind: string, text: string?, extra: { [string]: any }?)
	local payload = extra or {}
	payload.Kind, payload.Text = kind, text
	Remotes.Get("Notify"):FireClient(player, payload)
end

function Remotes.NotifyAll(kind: string, text: string?, extra: { [string]: any }?)
	local payload = extra or {}
	payload.Kind, payload.Text = kind, text
	Remotes.Get("Notify"):FireAllClients(payload)
end

return Remotes
