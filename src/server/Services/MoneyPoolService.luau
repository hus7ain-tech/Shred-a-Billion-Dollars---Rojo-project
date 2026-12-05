local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local FormatNumber = require(ReplicatedStorage.Shared.Utilities.FormatNumber)

-- Turns a pile balance into the visual pile. Each chunk stands for an equal share of the starting balance.
-- Chunks leave from the top down with a short shrink tween and regrow bottom-up on a restock, so the pile
-- never pops in or out as a whole. Tweens run only for chunks that actually change state.
local MoneyPoolService = {}

local depletedByPlot: { [number]: number } = {}

function MoneyPoolService.Update(plot, pile: number)
	local pool = plot.Pool
	local chunks = pool.Chunks
	local fraction = math.clamp(pile / EconomyConfig.VaultStartingBalance, 0, 1)
	local target = #chunks - math.ceil(fraction * #chunks) -- chunks 1..target are gone
	local current = depletedByPlot[plot.Index] or 0

	if target > current then
		for index = current + 1, target do
			local chunk = chunks[index]
			local delaySeconds = math.min(index - current - 1, 20) * 0.03
			chunk.Band.Transparency = 1
			TweenService:Create(chunk.Brick, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, delaySeconds), { Size = chunk.Size * 0.15, Transparency = 1 }):Play()
		end
	elseif target < current then
		for index = current, target + 1, -1 do
			local chunk = chunks[index]
			local delaySeconds = math.min(current - index, 40) * 0.02
			chunk.Brick.Size = chunk.Size * 0.15
			local tween = TweenService:Create(chunk.Brick, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, delaySeconds), { Size = chunk.Size, Transparency = 0 })
			tween.Completed:Once(function()
				if (depletedByPlot[plot.Index] or 0) < index then
					chunk.Band.Transparency = 0
				end
			end)
			tween:Play()
		end
	end
	depletedByPlot[plot.Index] = target

	for _, bill in pool.Loose do
		bill.Part.Transparency = if fraction > bill.Threshold then 0 else 1
	end
	plot.PileLabel.Text = "CASH IN THE PILE\n$" .. FormatNumber.Commas(pile)
end

return MoneyPoolService
