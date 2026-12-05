--!strict
local Players = game:GetService("Players")

local Validation = {}

local limiterTables: { { [number]: number } } = {}
Players.PlayerRemoving:Connect(function(player)
	for _, last in limiterTables do
		last[player.UserId] = nil
	end
end)

function Validation.IsFiniteNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Per-player cooldown: Check() returns false when the player acted less than `minInterval` seconds ago.
function Validation.NewRateLimiter(minInterval: number)
	local last: { [number]: number } = {}
	table.insert(limiterTables, last)
	return {
		Check = function(player: Player): boolean
			local now = os.clock()
			if now - (last[player.UserId] or -math.huge) < minInterval then
				return false
			end
			last[player.UserId] = now
			return true
		end,
	}
end

-- The root part of a living character, or nil.
function Validation.GetRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function Validation.IsWithin(player: Player, position: Vector3, maxDistance: number): boolean
	local root = Validation.GetRoot(player)
	return root ~= nil and (root.Position - position).Magnitude <= maxDistance
end

return Validation
