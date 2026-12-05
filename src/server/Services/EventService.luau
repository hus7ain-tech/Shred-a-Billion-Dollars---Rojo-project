local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local EventConfig = require(ReplicatedStorage.Shared.Config.EventConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

-- Server-wide timed events. One runs at a time. Other services read its modifiers through GetModifier;
-- clients read the Workspace attributes (EventId, EventName, EventEndsAt) for the banner and ambience.
local EventService = {}

local active: any = nil
local startedListeners, endedListeners = {}, {}

-- Multiplier contributed by the running event for `key` (Points, ShredSpeed, SpawnRate, SpecialChance), or 1.
function EventService.GetModifier(key: string): number
	local value = active and active.Modifiers[key]
	return if value then value else 1
end

function EventService.GetActive()
	return active
end

function EventService.OnStarted(callback) table.insert(startedListeners, callback) end
function EventService.OnEnded(callback) table.insert(endedListeners, callback) end

local function run(event)
	active = event
	Workspace:SetAttribute("EventName", event.Name)
	Workspace:SetAttribute("EventEndsAt", Workspace:GetServerTimeNow() + event.Duration)
	Workspace:SetAttribute("EventId", event.Id) -- set last: clients react to this one
	Remotes.NotifyAll("EventStarted", string.format("%s: %s", event.Name, event.Description))
	for _, callback in startedListeners do
		task.spawn(callback, event)
	end
	task.wait(event.Duration)
	active = nil
	Workspace:SetAttribute("EventId", "")
	Remotes.NotifyAll("EventEnded", event.Name .. " has ended.")
	for _, callback in endedListeners do
		task.spawn(callback, event)
	end
end

function EventService.Init()
	Workspace:SetAttribute("EventId", "")
end

function EventService.Start()
	if not EventConfig.Enabled then
		return
	end
	task.spawn(function()
		local rng = Random.new()
		task.wait(EventConfig.FirstDelay)
		while true do
			-- Weighted random pick.
			local total = 0
			for _, event in EventConfig.Events do
				total += event.Weight
			end
			local roll = rng:NextNumber() * total
			local chosen = EventConfig.Events[1]
			for _, event in EventConfig.Events do
				roll -= event.Weight
				if roll <= 0 then
					chosen = event
					break
				end
			end
			run(chosen)
			task.wait(rng:NextNumber(EventConfig.IntervalMin, EventConfig.IntervalMax)) -- cooldown between events
		end
	end)
end

return EventService
