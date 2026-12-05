-- Loads every service, then runs Init (wire-up, no yielding) and Start (connect events, start loops) in order.
local Services = script.Parent:WaitForChild("Services")

local ORDER = {
	"PlayerDataService", "PlotService", "EventService", "VaultService", "UpgradeService",
	"CarryService", "CashService", "PowerUpService", "RebirthService", "ShredderService", "LeaderboardService",
}

local loaded = {}
for _, name in ORDER do
	loaded[name] = require(Services:WaitForChild(name))
end

for _, phase in { "Init", "Start" } do
	for _, name in ORDER do
		local method = loaded[name][phase]
		if method then
			local ok, err = xpcall(method, debug.traceback)
			if not ok then
				warn(string.format("[Main] %s.%s failed:\n%s", name, phase, tostring(err)))
			end
		end
	end
end

print("[Main] Shred a Billion Dollars: server ready")
