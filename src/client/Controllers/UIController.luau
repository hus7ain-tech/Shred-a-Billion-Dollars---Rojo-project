local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticConfig = require(Shared.Config.CosmeticConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local PowerUpConfig = require(Shared.Config.PowerUpConfig)
local RebirthConfig = require(Shared.Config.RebirthConfig)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local FormatNumber = require(Shared.Utilities.FormatNumber)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer

-- Builds the whole interface in code and keeps it in sync with the Player attributes the server
-- replicates. The UI never decides anything: buttons only send an id to the server.
local UIController = {}

local C = {
	Panel = Color3.fromRGB(20, 24, 30), Card = Color3.fromRGB(30, 36, 44), Stroke = Color3.fromRGB(72, 82, 96),
	Text = Color3.fromRGB(236, 240, 245), Dim = Color3.fromRGB(150, 160, 174), Ink = Color3.fromRGB(16, 20, 24),
	Green = Color3.fromRGB(104, 214, 126), Gold = Color3.fromRGB(255, 205, 80), Red = Color3.fromRGB(235, 92, 86), Blue = Color3.fromRGB(96, 172, 255),
}
local CENTER = Enum.TextXAlignment.Center

local controllers
local root: Frame
local uiScale: UIScale
local hud: { [string]: any } = {}
local panels: { [string]: Frame } = {}
local openPanel: string? = nil
local upgradeRows: { [string]: any } = {}
local powerButtons: { [string]: TextButton } = {}
local cosmeticButtons: { [string]: { [string]: TextButton } } = {}
local rebirthUi: { [string]: any } = {}
local rebirthArmedUntil = 0
local dirty = true

---------------------------------------------------------------------------------------------------
-- Small constructors
---------------------------------------------------------------------------------------------------
local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = (Instance.new :: any)(className)
	for key, value in props do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

local function frame(parent: Instance, props: { [string]: any }): Frame
	local instance = new("Frame", { BackgroundColor3 = C.Card, BorderSizePixel = 0 })
	for key, value in props do
		instance[key] = value
	end
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, instance)
	instance.Parent = parent
	return instance
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local instance = new("TextLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextColor3 = C.Text, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
	for key, value in props do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

-- Activated fires for mouse, touch and gamepad alike.
local function button(parent: Instance, props: { [string]: any }, onClick: () -> ()): TextButton
	local instance = new("TextButton", { BackgroundColor3 = C.Green, BorderSizePixel = 0, AutoButtonColor = true, Font = Enum.Font.GothamBold, TextColor3 = C.Ink, TextSize = 15, Text = "" })
	for key, value in props do
		instance[key] = value
	end
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, instance)
	instance.Parent = parent
	instance.Activated:Connect(function()
		onClick()
	end)
	return instance
end

local function attr(name: string, default: any): any
	local value = player:GetAttribute(name)
	return if value == nil then default else value
end

local function formatValue(def, value: number): string
	local kind = def.Format
	if kind == "Money" then
		return FormatNumber.Money(value)
	elseif kind == "Rate" then
		return FormatNumber.Money(value) .. "/s"
	elseif kind == "Speed" then
		return string.format("%.0f studs/s", value)
	elseif kind == "Seconds" then
		return string.format("%.2fs", value)
	elseif kind == "Multiplier" then
		return string.format("x%.2f", value)
	elseif kind == "BonusSeconds" then
		return string.format("+%.0fs", value)
	elseif kind == "Bonus" then
		return string.format("+%.1fx", value)
	end
	return tostring(value)
end

---------------------------------------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------------------------------------
function UIController.ClosePanel()
	for _, panel in panels do
		panel.Visible = false
	end
	openPanel = nil
	GuiService.SelectedObject = nil
	ContextActionService:UnbindAction("ClosePanel")
end

function UIController.OpenPanel(name: string)
	if not panels[name] then
		return
	end
	for panelName, panel in panels do
		panel.Visible = panelName == name
	end
	openPanel = name
	dirty = true
	-- Gamepad: move the selection into the panel and let B close it.
	if string.find(UserInputService:GetLastInputType().Name, "Gamepad") then
		GuiService.SelectedObject = panels[name]:FindFirstChildWhichIsA("TextButton", true)
	end
	ContextActionService:BindAction("ClosePanel", function(_, inputState: Enum.UserInputState)
		if inputState == Enum.UserInputState.Begin then
			UIController.ClosePanel()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonB)
end

function UIController.TogglePanel(name: string)
	if openPanel == name then
		UIController.ClosePanel()
	else
		UIController.OpenPanel(name)
	end
end

local function makePanel(name: string, title: string): ScrollingFrame
	local panel = frame(root, { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 430), BackgroundColor3 = C.Panel, Visible = false, ZIndex = 10 })
	new("UIStroke", { Color = C.Stroke, Thickness = 2 }, panel)
	text(panel, { Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -80, 0, 30), TextSize = 22, Text = title })
	button(panel, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(36, 30), Text = "X", BackgroundColor3 = C.Red, TextColor3 = C.Text }, UIController.ClosePanel)
	local scroll = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 1, -62), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, panel)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	panels[name] = panel
	return scroll
end

---------------------------------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------------------------------
local function buildHud()
	local gui = new("ScreenGui", { Name = "ShredHUD", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5 }, player:WaitForChild("PlayerGui"))
	root = new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, gui)
	uiScale = new("UIScale", {}, root)

	-- Top centre: points, progress toward the next rebirth, event banner, toasts.
	local top = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(440, 80) }, root)
	hud.Points = text(top, { Size = UDim2.new(1, 0, 0, 44), TextSize = 38, TextColor3 = C.Gold, TextXAlignment = CENTER, TextStrokeTransparency = 0.6 })
	local bar = frame(top, { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = C.Panel, ClipsDescendants = true })
	hud.ProgressFill = frame(bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Green })
	hud.ProgressText = text(bar, { Size = UDim2.fromScale(1, 1), TextSize = 13, TextXAlignment = CENTER, ZIndex = 2 })
	hud.Banner = text(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(440, 28), TextSize = 15, TextXAlignment = CENTER, TextColor3 = C.Ink, BackgroundTransparency = 0.1, BackgroundColor3 = C.Gold, Visible = false })
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, hud.Banner)
	hud.Toasts = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 126), Size = UDim2.fromOffset(380, 150) }, root)
	new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, hud.Toasts)

	-- Left: carrying, vault remaining, lifetime shredded, rebirth, plus a stamina bar.
	local left = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(220, 254) }, root)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, left)
	local function stat(key: string, caption: string, order: number, color: Color3): Frame
		local card = frame(left, { Size = UDim2.new(1, 0, 0, 54), LayoutOrder = order, BackgroundTransparency = 0.15, ClipsDescendants = true })
		text(card, { Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 16), TextSize = 12, TextColor3 = C.Dim, Text = caption })
		hud[key] = text(card, { Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -20, 0, 24), TextSize = 19, TextColor3 = color })
		return card
	end
	local carryCard = stat("Carrying", "CARRYING", 1, C.Text)
	hud.CarryFill = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0, 0, 0, 4), BackgroundColor3 = C.Green, BorderSizePixel = 0 }, carryCard)
	stat("Vault", "VAULT REMAINING", 2, C.Green)
	stat("Lifetime", "LIFETIME SHREDDED", 3, C.Text)
	stat("Rebirth", "REBIRTH", 4, C.Gold)
	local staminaBack = frame(left, { Size = UDim2.new(1, 0, 0, 8), LayoutOrder = 5, BackgroundColor3 = C.Panel })
	hud.Stamina = frame(staminaBack, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Blue })

	-- Right: menu buttons (the terminals in the vault open the same panels).
	local right = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(140, 160) }, root)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, right)
	for order, def in { { "Upgrades", C.Green }, { "Rebirth", C.Gold }, { "Customize", C.Blue } } do
		button(right, { Size = UDim2.new(1, 0, 0, 48), LayoutOrder = order, Text = string.upper(def[1]), BackgroundColor3 = def[2] }, function()
			UIController.TogglePanel(def[1])
		end)
	end

	-- Bottom centre: power-ups (keys 1-4 on a keyboard).
	local powerBar = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(#PowerUpConfig.Order * 124 - 8, 56) }, root)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, powerBar)
	for order, id in PowerUpConfig.Order do
		local item = button(powerBar, { Size = UDim2.fromOffset(116, 56), LayoutOrder = order, BackgroundColor3 = C.Card, TextColor3 = C.Dim, TextSize = 13 }, function()
			Remotes.Get("ActivatePowerUp"):FireServer(id)
		end)
		new("UIStroke", { Color = PowerUpConfig.PowerUps[id].Color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, item)
		powerButtons[id] = item
	end
	hud.Ticker = text(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -78), Size = UDim2.fromOffset(420, 28), TextSize = 22, TextXAlignment = CENTER, TextColor3 = C.Green, TextTransparency = 1, TextStrokeTransparency = 1 })
	hud.Warning = text(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112), Size = UDim2.fromOffset(460, 26), TextSize = 14, TextXAlignment = CENTER, BackgroundTransparency = 0.1, BackgroundColor3 = C.Red, Text = "SAVE NOT LOADED: this session will not be saved. Rejoin to retry.", Visible = false })
end

---------------------------------------------------------------------------------------------------
-- Upgrades panel
---------------------------------------------------------------------------------------------------
local function buildUpgrades()
	local scroll = makePanel("Upgrades", "UPGRADES")
	local order = 0
	local lastCategory: string? = nil
	for _, id in UpgradeConfig.Order do
		local def = UpgradeConfig.Upgrades[id]
		if def.Category ~= lastCategory then
			lastCategory = def.Category
			order += 1
			text(scroll, { Size = UDim2.new(1, -10, 0, 24), LayoutOrder = order, TextSize = 14, TextColor3 = C.Gold, Text = string.upper(def.Category) })
		end
		order += 1
		local row = frame(scroll, { Size = UDim2.new(1, -10, 0, 60), LayoutOrder = order })
		text(row, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -170, 0, 20), Text = def.Name })
		local detail = text(row, { Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -170, 0, 20), TextSize = 13, TextColor3 = C.Dim, Font = Enum.Font.Gotham })
		local buy = button(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(140, 42) }, function()
			Remotes.Get("PurchaseUpgrade"):FireServer(id)
		end)
		upgradeRows[id] = { Detail = detail, Buy = buy }
	end
end

-- Costs and values shown here come from the same shared config the server charges from.
local function refreshUpgrades(points: number)
	for id, row in upgradeRows do
		local def = UpgradeConfig.Upgrades[id]
		local level = attr("Upg_" .. id, 0)
		local maxed = level >= def.MaxLevel
		local cost = UpgradeConfig.GetCost(id, level)
		if def.Format == "Unlock" then
			row.Detail.Text = if maxed then "Unlocked. Kept through rebirths." else def.Description
			row.Buy.Text = if maxed then "OWNED" else FormatNumber.Abbreviate(cost) .. " pts"
		elseif maxed then
			row.Detail.Text = string.format("MAX (Lv %d)  |  %s", level, formatValue(def, UpgradeConfig.GetValue(id, level)))
			row.Buy.Text = "MAX"
		else
			row.Detail.Text = string.format("Lv %d/%d  |  %s > %s", level, def.MaxLevel, formatValue(def, UpgradeConfig.GetValue(id, level)), formatValue(def, UpgradeConfig.GetValue(id, level + 1)))
			row.Buy.Text = FormatNumber.Abbreviate(cost) .. " pts"
		end
		local affordable = not maxed and points >= cost
		row.Buy.BackgroundColor3 = if maxed then C.Stroke elseif affordable then C.Green else C.Card
		row.Buy.TextColor3 = if affordable then C.Ink else C.Dim
	end
end

---------------------------------------------------------------------------------------------------
-- Rebirth panel (with a two-press confirmation)
---------------------------------------------------------------------------------------------------
local function buildRebirth()
	local scroll = makePanel("Rebirth", "REBIRTH")
	rebirthUi.Status = text(scroll, { Size = UDim2.new(1, -10, 0, 44), LayoutOrder = 1, TextSize = 18, TextWrapped = true })
	rebirthUi.Requirement = text(scroll, { Size = UDim2.new(1, -10, 0, 40), LayoutOrder = 2, TextSize = 15, TextColor3 = C.Dim, TextWrapped = true })
	text(scroll, { Size = UDim2.new(1, -10, 0, 56), LayoutOrder = 3, TextSize = 14, TextColor3 = C.Red, TextWrapped = true, Text = "RESETS: points, every levelled upgrade, carried cash, hopper contents and the vault (back to a fresh " .. FormatNumber.Money(EconomyConfig.VaultStartingBalance) .. ")." })
	text(scroll, { Size = UDim2.new(1, -10, 0, 56), LayoutOrder = 4, TextSize = 14, TextColor3 = C.Green, TextWrapped = true, Text = "KEPT: lifetime totals and statistics, rebirth count, permanent multiplier, power-up unlocks, cosmetics and leaderboard rank." })
	rebirthUi.Button = button(scroll, { Size = UDim2.new(1, -10, 0, 50), LayoutOrder = 5, BackgroundColor3 = C.Gold, TextSize = 18 }, function()
		if not rebirthUi.Eligible then
			return
		end
		if os.clock() < rebirthArmedUntil then
			rebirthArmedUntil = 0
			Remotes.Get("RequestRebirth"):FireServer() -- the server re-checks the requirement
			UIController.ClosePanel()
		else
			rebirthArmedUntil = os.clock() + 4 -- a second press within four seconds confirms
			dirty = true
		end
	end)
end

local function refreshRebirth()
	local rebirths = attr("Rebirths", 0)
	local tier = RebirthConfig.GetTier(rebirths + 1)
	local progress = attr(if RebirthConfig.RequirementStat == "RunTotalShredded" then "RunShredded" else "LifetimeShredded", 0)
	local eligible = progress >= tier.Requirement
	rebirthUi.Eligible = eligible
	rebirthUi.Status.Text = string.format("Rebirth %d. Points are x%s now and x%s after the next rebirth.", rebirths, tostring(attr("PermanentMultiplier", 1)), tostring(tier.Multiplier))
	rebirthUi.Requirement.Text = string.format("Next rebirth: destroy %s. You are at %s.", FormatNumber.Money(tier.Requirement), FormatNumber.Money(progress))
	rebirthUi.Button.Text = if not eligible then "LOCKED" elseif os.clock() < rebirthArmedUntil then "PRESS AGAIN TO CONFIRM" else "REBIRTH"
	rebirthUi.Button.BackgroundColor3 = if eligible then C.Gold else C.Stroke
	hud.ProgressFill.Size = UDim2.fromScale(math.clamp(progress / tier.Requirement, 0, 1), 1)
	hud.ProgressText.Text = string.format("Rebirth %d: %s / %s", rebirths + 1, FormatNumber.Money(progress), FormatNumber.Money(tier.Requirement))
end

---------------------------------------------------------------------------------------------------
-- Customize panel
---------------------------------------------------------------------------------------------------
local function buildCustomize()
	local scroll = makePanel("Customize", "CUSTOMIZE VAULT")
	for order, slot in CosmeticConfig.Slots do
		text(scroll, { Size = UDim2.new(1, -10, 0, 22), LayoutOrder = order * 2 - 1, TextSize = 14, TextColor3 = C.Gold, Text = string.upper(CosmeticConfig.SlotNames[slot]) })
		local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -10, 0, 46), LayoutOrder = order * 2 }, scroll)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)
		cosmeticButtons[slot] = {}
		for index, item in CosmeticConfig.Items[slot] do
			cosmeticButtons[slot][item.Id] = button(row, { Size = UDim2.fromOffset(134, 46), LayoutOrder = index, TextSize = 12 }, function()
				Remotes.Get("CosmeticAction"):FireServer(slot, item.Id)
			end)
		end
	end
end

local function refreshCustomize(points: number)
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(attr("Cosmetics", "{}"))
	end)
	local unlocked = (ok and decoded.Unlocked) or {}
	local selected = (ok and decoded.Selected) or {}
	local stats = { Rebirths = attr("Rebirths", 0), Lifetime = attr("LifetimeShredded", 0), MachineTier = attr("MachineTierMax", 1), Purchased = unlocked }
	for slot, buttons in cosmeticButtons do
		local equipped = selected[slot] or CosmeticConfig.Defaults[slot]
		for _, item in CosmeticConfig.Items[slot] do
			local status: string, color: Color3
			if equipped == item.Id then
				status, color = "EQUIPPED", C.Green
			elseif CosmeticConfig.IsUnlocked(stats, slot, item) then
				status, color = "EQUIP", C.Blue
			elseif item.Unlock.Cost then
				status, color = FormatNumber.Abbreviate(item.Unlock.Cost) .. " pts", if points >= item.Unlock.Cost then C.Gold else C.Card
			else
				status, color = CosmeticConfig.DescribeUnlock(item.Unlock), C.Card
			end
			local item_button = buttons[item.Id]
			item_button.Text = item.Name .. "\n" .. status
			item_button.BackgroundColor3 = color
			item_button.TextColor3 = if color == C.Card then C.Dim else C.Ink
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------------------------------
local function refreshHud()
	local points = attr("Points", 0)
	local carrying, capacity = attr("Carrying", 0), math.max(attr("Capacity", 1), 1)
	hud.Points.Text = FormatNumber.Abbreviate(points) .. " pts"
	hud.Carrying.Text = string.format("%s / %s", FormatNumber.Money(carrying), FormatNumber.Money(capacity))
	hud.CarryFill.Size = UDim2.new(math.clamp(carrying / capacity, 0, 1), 0, 0, 4)
	hud.CarryFill.BackgroundColor3 = if carrying >= capacity then C.Red else C.Green
	hud.Vault.Text = "$" .. FormatNumber.Commas(attr("VaultRemaining", 0))
	hud.Lifetime.Text = FormatNumber.Money(attr("LifetimeShredded", 0))
	hud.Rebirth.Text = string.format("%d  (x%s points)", attr("Rebirths", 0), tostring(attr("PermanentMultiplier", 1)))
	hud.Warning.Visible = attr("DataTemporary", false)
	refreshRebirth()
	if openPanel == "Upgrades" then
		refreshUpgrades(points)
	elseif openPanel == "Customize" then
		refreshCustomize(points)
	end
end

-- Countdown texts: power-up buttons, event banner, stamina.
local function refreshTimers()
	local now = Workspace:GetServerTimeNow()
	for id, item in powerButtons do
		local def = PowerUpConfig.PowerUps[id]
		local activeFor = attr("PU_" .. id .. "_Until", 0) - now
		local readyIn = attr("PU_" .. id .. "_Ready", 0) - now
		local status: string, background: Color3, foreground: Color3
		if attr("Upg_Unlock_" .. id, 0) < 1 then
			status, background, foreground = "LOCKED", C.Card, C.Dim
		elseif activeFor > 0 then
			status, background, foreground = string.format("ACTIVE %ds", math.ceil(activeFor)), C.Gold, C.Ink
		elseif readyIn > 0 then
			status, background, foreground = string.format("%ds", math.ceil(readyIn)), C.Card, C.Dim
		else
			status, background, foreground = "READY", def.Color, C.Ink
		end
		item.Text = def.Short .. "\n" .. status
		item.BackgroundColor3 = background
		item.TextColor3 = foreground
	end

	local eventId = Workspace:GetAttribute("EventId")
	if typeof(eventId) == "string" and eventId ~= "" then
		local remaining = (Workspace:GetAttribute("EventEndsAt") or now) - now
		hud.Banner.Text = string.format("%s  -  %s", string.upper(Workspace:GetAttribute("EventName") or eventId), FormatNumber.Time(remaining))
		hud.Banner.Visible = true
	else
		hud.Banner.Visible = false
	end
	hud.Stamina.Size = UDim2.fromScale(controllers.MovementController.GetStamina(), 1)
end

---------------------------------------------------------------------------------------------------
-- Notifications
---------------------------------------------------------------------------------------------------
local STYLE = {
	Error = C.Red, BagFull = C.Red,
	Shredded = C.Green, UpgradePurchased = C.Green, Restocked = C.Green,
	Milestone = C.Gold, RebirthAvailable = C.Gold, Rebirth = C.Gold, VaultCleared = C.Gold, Rare = C.Gold, EventStarted = C.Gold,
	PowerUp = C.Blue,
}
local lastToast: { [string]: number } = {}
local toastCount = 0
local tickerToken = 0

local function toast(message: string, color: Color3)
	local now = os.clock()
	if lastToast[message] and now - lastToast[message] < 1.5 then
		return -- the same message a moment ago: do not stack popups
	end
	toastCount += 1
	if toastCount % 40 == 0 then
		table.clear(lastToast)
	end
	lastToast[message] = now
	local labels = {}
	for _, child in hud.Toasts:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
	table.sort(labels, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = 1, #labels - 3 do
		labels[index]:Destroy() -- at most four on screen
	end
	local label = text(hud.Toasts, { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = toastCount, TextSize = 14, TextXAlignment = CENTER, TextColor3 = color, BackgroundTransparency = 0.15, BackgroundColor3 = C.Panel, TextWrapped = true, Text = message })
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, label)
	task.delay(3.5, function()
		if label.Parent then
			local tween = TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
			tween:Play()
			tween.Completed:Wait()
			label:Destroy()
		end
	end)
end

-- Pickups and feeds use one small ticker line instead of a popup each.
local function ticker(message: string, color: Color3)
	tickerToken += 1
	local token = tickerToken
	local label = hud.Ticker
	label.Text = message
	label.TextColor3 = color
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.5
	task.delay(0.9, function()
		if token == tickerToken then
			TweenService:Create(label, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function onNotify(payload)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.Kind == "Collected" then
		ticker("+" .. FormatNumber.Money(payload.Amount or 0), if payload.Golden then C.Gold else C.Green)
	elseif payload.Kind == "Fed" then
		ticker(FormatNumber.Money(payload.Amount or 0) .. " into the shredder", C.Text)
	elseif typeof(payload.Text) == "string" then
		toast(payload.Text, STYLE[payload.Kind] or C.Text)
	end
end

---------------------------------------------------------------------------------------------------
-- Responsive scale: the layout is designed for 1100 x 620 and scaled to fit any screen.
---------------------------------------------------------------------------------------------------
local function updateScale()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local size = camera.ViewportSize
	local scale = math.clamp(math.min(size.X / 1100, size.Y / 620), 0.55, 1.3)
	uiScale.Scale = scale
	root.Size = UDim2.fromScale(1 / scale, 1 / scale) -- so the scaled root still covers the whole screen
end

function UIController.Init(loaded)
	controllers = loaded
end

function UIController.Start()
	buildHud()
	buildUpgrades()
	buildRebirth()
	buildCustomize()
	updateScale()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end
	player.AttributeChanged:Connect(function()
		dirty = true
	end)
	Remotes.Get("Notify").OnClientEvent:Connect(onNotify)

	-- One low-frequency loop: the HUD is redrawn only when an attribute changed, plus the countdown texts.
	task.spawn(function()
		local reported = false
		while true do
			local ok, err = pcall(function()
				if dirty or openPanel == "Rebirth" then
					dirty = false
					refreshHud()
				end
				refreshTimers()
			end)
			if not ok and not reported then
				reported = true
				warn("[UIController] refresh failed: " .. tostring(err))
			end
			task.wait(0.1)
		end
	end)
end

return UIController
