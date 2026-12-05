-- Loads every controller, then runs Init(controllers) and Start(controllers) in order.
local Controllers = script.Parent:WaitForChild("Controllers")

local ORDER = { "AudioController", "MovementController", "CameraController", "EffectsController", "UIController", "InteractionController" }

local loaded = {}
for _, name in ORDER do
	loaded[name] = require(Controllers:WaitForChild(name))
end

for _, phase in { "Init", "Start" } do
	for _, name in ORDER do
		local method = loaded[name][phase]
		if method then
			local ok, err = xpcall(method, debug.traceback, loaded)
			if not ok then
				warn(string.format("[Client] %s.%s failed:\n%s", name, phase, tostring(err)))
			end
		end
	end
end
