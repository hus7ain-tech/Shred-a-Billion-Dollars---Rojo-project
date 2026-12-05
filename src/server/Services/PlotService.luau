local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Generators = script.Parent.Parent.World.Generators
local EnvironmentGenerator = require(Generators.EnvironmentGenerator)
local MoneyPoolGenerator = require(Generators.MoneyPoolGenerator)
local ShredderGenerator = require(Generators.ShredderGenerator)
local VaultGenerator = require(Generators.VaultGenerator)

local PlotService = {}
PlotService.Boards = {} :: { [string]: TextLabel } -- leaderboard labels, filled in Init

local plots = {} -- [index] = plot refs (see VaultGenerator.Build) + Pool, Shredder, Painted, Owner
local byPlayer: { [Player]: any } = {}
local lobbyCFrame = GameConfig.WorldOrigin

-- Generates the whole complex once, at server start, and parents it in a single step.
function PlotService.Init()
	local V = GameConfig.Vault
	local world = Instance.new("Folder")
	world.Name = "VaultComplex"
	EnvironmentGenerator.ConfigureLighting()
	local environment = EnvironmentGenerator.Build(world)
	lobbyCFrame = environment.LobbyCFrame
	PlotService.Boards = environment.Boards

	for index = 1, GameConfig.MaxPlots do
		local origin = EnvironmentGenerator.GetPlotCFrame(index)
		local plot = VaultGenerator.Build(world, index, origin, V.AccentColors[(index - 1) % #V.AccentColors + 1])
		plot.Pool = MoneyPoolGenerator.Build(plot.Model, origin * CFrame.new(V.PoolOffset), index)
		plot.Shredder = ShredderGenerator.Build(plot.Model, origin * CFrame.new(V.ShredderOffset) * CFrame.Angles(0, math.pi / 2, 0))
		-- Index every paintable instance once so cosmetics never have to search the model again.
		plot.Painted = {}
		for _, instance in plot.Model:GetDescendants() do
			local paint = instance:GetAttribute("Paint")
			if paint then
				plot.Painted[paint] = plot.Painted[paint] or {}
				table.insert(plot.Painted[paint], instance)
			end
		end
		plots[index] = plot
	end
	world.Parent = Workspace
end

function PlotService.GetPlots()
	return plots
end

function PlotService.GetPlot(player: Player)
	return byPlayer[player]
end

-- Gives the player the first free vault, or nil when the server is full.
function PlotService.Assign(player: Player)
	if byPlayer[player] then
		return byPlayer[player]
	end
	for _, plot in plots do
		if not plot.Owner then
			plot.Owner = player
			byPlayer[player] = plot
			plot.Model:SetAttribute("OwnerUserId", player.UserId)
			plot.Gate:SetAttribute("OwnerUserId", player.UserId)
			player:SetAttribute("PlotIndex", plot.Index)
			return plot
		end
	end
	return nil
end

function PlotService.Release(player: Player)
	local plot = byPlayer[player]
	if not plot then
		return
	end
	byPlayer[player] = nil
	plot.Owner = nil
	plot.Model:SetAttribute("OwnerUserId", 0)
	plot.Gate:SetAttribute("OwnerUserId", 0)
end

-- Moves the character into its own vault (or the corridor for spectators).
function PlotService.PlaceCharacter(player: Player)
	local character = player.Character
	local root = character and character:WaitForChild("HumanoidRootPart", 10)
	if not character or not root then
		return
	end
	task.wait() -- let the engine finish its own spawn placement first
	local plot = byPlayer[player]
	if player.Character == character then
		character:PivotTo(if plot then plot.SpawnCFrame else lobbyCFrame)
	end
end

function PlotService.Start()
	local function onPlayer(player: Player)
		player.DevEnableMouseLock = false -- Left Shift is sprint in this game
		player.CharacterAdded:Connect(function()
			PlotService.PlaceCharacter(player)
		end)
		if player.Character then
			task.spawn(PlotService.PlaceCharacter, player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return PlotService
