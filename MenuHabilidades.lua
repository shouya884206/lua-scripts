-- MenuHabilidades.lua
-- * Disparo directo de 1 solo tiro al tocar cualquier lado libre en Android
-- * Sin bloqueo artificial de cooldown: dispara al instante cuando el arma ya está lista
-- * Excluye compañeros (Todo Juego y Duels) + mantiene ventana ancha con 3 casillas superiores

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
if not player then return end
local playerGui = player:WaitForChild("PlayerGui")

local Config
pcall(function()
	Config = require(ReplicatedStorage:WaitForChild("Shared", 3):WaitForChild("Config", 3))
end)

--------------------------------------------------------------------
-- Configuración y paleta
--------------------------------------------------------------------
local CFG = {
	DEFAULT_SPEED = 16,
	DEFAULT_JUMP = 50,
	AIM_MAX_DISTANCE_ALL = 260,
	AIM_MAX_DISTANCE_DUELS = 340,
	ANTENNA_MAX_DISTANCE = 140,
	SNAP_PULSE_DURATION = 0.02,
	BIND_NAME = "MenuHabilidades_RenderLoop",
}

local UI = {
	PANEL_BG   = Color3.fromRGB(16, 18, 28),
	CARD_BG    = Color3.fromRGB(26, 29, 44),
	BTN_BG     = Color3.fromRGB(40, 45, 66),
	ACCENT     = Color3.fromRGB(0, 210, 255),
	DUELS_C    = Color3.fromRGB(255, 145, 45),
	ON_COLOR   = Color3.fromRGB(0, 195, 115),
	OFF_COLOR  = Color3.fromRGB(165, 52, 65),
	FIRE_RED   = Color3.fromRGB(245, 58, 72),
	ANTENNA_C  = Color3.fromRGB(255, 195, 45),
	TEXT_MAIN  = Color3.fromRGB(245, 248, 255),
	TEXT_MUTED = Color3.fromRGB(170, 180, 205),
}

local state = {
	activeTab = "Movimiento",
	speedOn = false, speed = 36,
	jumpOn  = false, jump  = 140,
	aimOn   = false,
	tapScreenShotOn = true,
	aimMode = "Todo Juego", -- "Todo Juego" | "Duels"
	aimPart = "Cuerpo",     -- "Cabeza" | "Cuerpo"
	antennaOn = false,
	shootButtonLocked = true,
	homeCFrame = nil,
	selectedEggObj = nil,
	selectedEggTitle = nil,
	returnOnEgg = true,
	watchingEgg = false,
}

--------------------------------------------------------------------
-- Personaje y teletransporte (siempre libre en Android)
--------------------------------------------------------------------
local humanoid
local humConns = {}

local function currentHumanoid()
	local c = player.Character
	if c then
		local h = c:FindFirstChildOfClass("Humanoid")
		if h and h.Parent then
			humanoid = h
			return h
		end
	end
	if humanoid and humanoid.Parent then
		return humanoid
	end
	return nil
end

local function rootPart()
	local c = player.Character
	return c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
end

local function applyStats()
	local hum = currentHumanoid()
	if not hum then return end
	hum.WalkSpeed = state.speedOn and state.speed or CFG.DEFAULT_SPEED
	hum.UseJumpPower = true
	local targetJump = state.jumpOn and state.jump or CFG.DEFAULT_JUMP
	hum.JumpPower = targetJump
	pcall(function()
		hum.JumpHeight = state.jumpOn and math.clamp(state.jump * 0.15, 7.2, 120) or 7.2
	end)
end

local function hookHumanoid(hum)
	for _, c in ipairs(humConns) do c:Disconnect() end
	table.clear(humConns)
	humanoid = hum
	table.insert(humConns, hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if state.speedOn and hum.WalkSpeed ~= state.speed then hum.WalkSpeed = state.speed end
	end))
	table.insert(humConns, hum:GetPropertyChangedSignal("JumpPower"):Connect(function()
		if state.jumpOn and hum.JumpPower ~= state.jump then hum.JumpPower = state.jump end
	end))
	applyStats()
end

local function onCharacter(char)
	hookHumanoid(char:WaitForChild("Humanoid"))
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end

local function teleportCFrame(cf)
	local root = rootPart()
	if not root or not cf then return end
	root.CFrame = cf
	root.AssemblyLinearVelocity = Vector3.zero
end

local function saveHomePoint()
	local root = rootPart()
	if not root then return false end
	state.homeCFrame = root.CFrame
	return true
end

local function returnToHome()
	if not state.homeCFrame then return false end
	teleportCFrame(state.homeCFrame)
	state.watchingEgg = false
	return true
end

--------------------------------------------------------------------
-- Helpers UI
--------------------------------------------------------------------
local function create(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do obj[k] = v end
	obj.Parent = parent
	return obj
end

local function addCorner(obj, radius)
	create("UICorner", { CornerRadius = radius or UDim.new(0, 10) }, obj)
end

local function addStroke(obj, color, thickness)
	return create("UIStroke", {
		Color = color or UI.BTN_BG,
		Thickness = thickness or 1.2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, obj)
end

local function makeButton(props, parent)
	local btn = create("TextButton", {
		BackgroundColor3 = UI.BTN_BG,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = UI.TEXT_MAIN,
		AutoButtonColor = true,
	}, parent)
	for k, v in pairs(props) do btn[k] = v end
	addCorner(btn, UDim.new(0, 8))
	return btn
end

local function makeLabel(props, parent)
	local lbl = create("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = UI.TEXT_MAIN,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	for k, v in pairs(props) do lbl[k] = v end
	return lbl
end

--------------------------------------------------------------------
-- Ventana ancha + 3 casillas superiores en fila
--------------------------------------------------------------------
local oldGui = playerGui:FindFirstChild("MenuHabilidades")
if oldGui then oldGui:Destroy() end

local gui = create("ScreenGui", {
	Name = "MenuHabilidades",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 999999,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local screenW = gui.AbsoluteSize.X
local screenH = gui.AbsoluteSize.Y
local panelW = math.clamp(math.floor(screenW * 0.56), 390, 480)
local panelH = math.clamp(math.floor(screenH * 0.78), 270, 410)
local startX = math.clamp(math.floor((screenW - panelW) * 0.5), 12, math.max(12, screenW - panelW - 12))

local main = create("Frame", {
	Name = "Menu",
	Size = UDim2.fromOffset(panelW, panelH),
	Position = UDim2.fromOffset(startX, 42),
	BackgroundColor3 = UI.PANEL_BG,
	Active = true,
}, gui)
addCorner(main, UDim.new(0, 14))
addStroke(main, UI.ACCENT, 1.8)

local header = create("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 36),
	BackgroundColor3 = UI.CARD_BG,
	Active = true,
}, main)
addCorner(header, UDim.new(0, 14))

makeLabel({
	Size = UDim2.new(1, -120, 1, 0),
	Position = UDim2.fromOffset(12, 0),
	Text = "⚡ Habilidades",
	Font = Enum.Font.GothamBold,
	TextSize = 15,
}, header)

local aimPill = makeLabel({
	Size = UDim2.fromOffset(72, 20),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -40, 0.5, 0),
	BackgroundTransparency = 0,
	BackgroundColor3 = UI.OFF_COLOR,
	Text = "AIM OFF",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextXAlignment = Enum.TextXAlignment.Center,
}, header)
addCorner(aimPill, UDim.new(1, 0))

local minBtn = makeButton({
	Size = UDim2.fromOffset(26, 26),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Text = "–",
	TextSize = 18,
}, header)

local tabBar = create("Frame", {
	Name = "TopTabs",
	Size = UDim2.new(1, -14, 0, 32),
	Position = UDim2.fromOffset(7, 41),
	BackgroundColor3 = UI.CARD_BG,
}, main)
addCorner(tabBar, UDim.new(0, 9))

local tabMoveBtn = makeButton({
	Size = UDim2.new(0.31, -3, 1, -6),
	Position = UDim2.fromOffset(3, 3),
	Text = "🏃 Movimiento",
	TextSize = 11,
}, tabBar)

local tabAimBtn = makeButton({
	Size = UDim2.new(0.36, -3, 1, -6),
	Position = UDim2.new(0.31, 1.5, 0, 3),
	Text = "🎯 Autoapuntado",
	TextSize = 11,
}, tabBar)

local tabEggBtn = makeButton({
	Size = UDim2.new(0.33, -4.5, 1, -6),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -3, 0, 3),
	Text = "🥚 Robar Huevo",
	TextSize = 11,
}, tabBar)

local contentArea = create("Frame", {
	Name = "ContentArea",
	Size = UDim2.new(1, -14, 1, -81),
	Position = UDim2.fromOffset(7, 77),
	BackgroundTransparency = 1,
}, main)

--------------------------------------------------------------------
-- 1. INTERFAZ MOVIMIENTO
--------------------------------------------------------------------
local panelMove = create("ScrollingFrame", {
	Name = "PanelMovimiento",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollingEnabled = true,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = UI.ACCENT,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Visible = true,
}, contentArea)

create("UIListLayout", {
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, panelMove)

local function createStatCard(order, titleText, valueKey, onKey, step, minVal, maxVal)
	local row = create("Frame", {
		Size = UDim2.new(1, -4, 0, 74),
		BackgroundColor3 = UI.CARD_BG,
		LayoutOrder = order,
	}, panelMove)
	addCorner(row, UDim.new(0, 10))
	addStroke(row, UI.BTN_BG, 1)

	makeLabel({
		Size = UDim2.new(1, -90, 0, 24),
		Position = UDim2.fromOffset(10, 5),
		Text = titleText,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
	}, row)

	local toggle = makeButton({
		Size = UDim2.fromOffset(66, 22),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		TextSize = 11,
	}, row)

	local minusBtn = makeButton({
		Size = UDim2.fromOffset(44, 30),
		Position = UDim2.fromOffset(10, 35),
		Text = "−",
		TextSize = 18,
	}, row)

	local box = create("TextBox", {
		Size = UDim2.new(1, -124, 0, 30),
		Position = UDim2.fromOffset(62, 35),
		BackgroundColor3 = UI.PANEL_BG,
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = UI.ACCENT,
	}, row)
	addCorner(box, UDim.new(0, 8))

	local plusBtn = makeButton({
		Size = UDim2.fromOffset(44, 30),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 35),
		Text = "+",
		TextSize = 18,
	}, row)

	local function refresh()
		box.Text = tostring(state[valueKey])
		toggle.Text = state[onKey] and "ON" or "OFF"
		toggle.BackgroundColor3 = state[onKey] and UI.ON_COLOR or UI.OFF_COLOR
	end

	local function setVal(v)
		state[valueKey] = math.clamp(math.floor(v + 0.5), minVal, maxVal)
		refresh()
		applyStats()
	end

	toggle.Activated:Connect(function()
		state[onKey] = not state[onKey]
		refresh()
		applyStats()
	end)
	minusBtn.Activated:Connect(function() setVal(state[valueKey] - step) end)
	plusBtn.Activated:Connect(function() setVal(state[valueKey] + step) end)
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then setVal(n) else refresh() end
	end)
	refresh()
end

createStatCard(1, "🏃 Velocidad de correr", "speed", "speedOn", 6,  0, 500)
createStatCard(2, "🦘 Velocidad de saltar", "jump",  "jumpOn",  20, 0, 600)

--------------------------------------------------------------------
-- 2. INTERFAZ AUTOAPUNTADO (1 tiro directo cuando esté lista)
--------------------------------------------------------------------
local panelAim = create("ScrollingFrame", {
	Name = "PanelAutoapuntado",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollingEnabled = true,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = UI.ACCENT,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Visible = false,
}, contentArea)

create("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, panelAim)

local aimCard = create("Frame", {
	Size = UDim2.new(1, -4, 0, 178),
	BackgroundColor3 = UI.CARD_BG,
	LayoutOrder = 1,
}, panelAim)
addCorner(aimCard, UDim.new(0, 10))
addStroke(aimCard, UI.BTN_BG, 1)

makeLabel({
	Size = UDim2.new(1, -90, 0, 22),
	Position = UDim2.fromOffset(10, 6),
	Text = "🎯 Autoapuntado (1 tiro)",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
}, aimCard)

local aimToggle = makeButton({
	Size = UDim2.fromOffset(64, 21),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 6),
	TextSize = 11,
}, aimCard)

local modeAllBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 28),
	Position = UDim2.fromOffset(8, 33),
	Text = "🌐 Todo Juego",
	TextSize = 11,
}, aimCard)

local modeDuelsBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 28),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 33),
	Text = "⚔️ Duels",
	TextSize = 11,
}, aimCard)

local partBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 27),
	Position = UDim2.fromOffset(8, 66),
	TextSize = 11,
}, aimCard)

local antennaBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 27),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 66),
	TextSize = 11,
}, aimCard)

local tapShotBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 27),
	Position = UDim2.fromOffset(8, 98),
	TextSize = 11,
}, aimCard)

local pinToggleRowBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 27),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 98),
	TextSize = 11,
}, aimCard)

local targetStatusLbl = makeLabel({
	Size = UDim2.new(1, -16, 0, 40),
	Position = UDim2.fromOffset(10, 132),
	Text = "1 tiro al rival al tocar pantalla · Sin bloqueo de cooldown",
	TextSize = 11,
	TextWrapped = true,
	TextColor3 = UI.TEXT_MUTED,
}, aimCard)

--------------------------------------------------------------------
-- 3. INTERFAZ ROBAR HUEVO
--------------------------------------------------------------------
local panelEgg = create("Frame", {
	Name = "PanelRobarHuevo",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Visible = false,
}, contentArea)

local eggTopCard = create("Frame", {
	Size = UDim2.new(1, 0, 0, 64),
	BackgroundColor3 = UI.CARD_BG,
}, panelEgg)
addCorner(eggTopCard, UDim.new(0, 10))
addStroke(eggTopCard, UI.BTN_BG, 1)

local searchEggBtn = makeButton({
	Size = UDim2.new(0.34, -6, 0, 26),
	Position = UDim2.fromOffset(6, 5),
	Text = "🔍 Buscar huevo",
	TextSize = 11,
	BackgroundColor3 = UI.PANEL_BG,
}, eggTopCard)
addStroke(searchEggBtn, UI.ACCENT, 1)

local saveLocBtn = makeButton({
	Size = UDim2.new(0.36, -6, 0, 26),
	Position = UDim2.new(0.34, 2, 0, 5),
	Text = "📍 Guardar ubicación",
	TextSize = 10,
	BackgroundColor3 = UI.PANEL_BG,
}, eggTopCard)
addStroke(saveLocBtn, UI.BTN_BG, 1)

local autoReturnBtn = makeButton({
	Size = UDim2.new(0.30, -8, 0, 26),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -6, 0, 5),
	TextSize = 10,
}, eggTopCard)

local tpEggActionBtn = makeButton({
	Size = UDim2.new(1, -12, 0, 24),
	Position = UDim2.fromOffset(6, 35),
	Text = "⚡ Teletransportarse",
	TextSize = 11,
	BackgroundColor3 = UI.ACCENT,
	TextColor3 = UI.PANEL_BG,
}, eggTopCard)

local eggList = create("ScrollingFrame", {
	Size = UDim2.new(1, 0, 1, -70),
	Position = UDim2.fromOffset(0, 70),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollingEnabled = true,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = UI.ACCENT,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, panelEgg)
create("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, eggList)

--------------------------------------------------------------------
-- Pestañas superiores
--------------------------------------------------------------------
local function setActiveTab(tabName)
	state.activeTab = tabName
	panelMove.Visible = (tabName == "Movimiento")
	panelAim.Visible  = (tabName == "Autoapuntado")
	panelEgg.Visible  = (tabName == "Robar Huevo")

	tabMoveBtn.BackgroundColor3 = (tabName == "Movimiento") and UI.ACCENT or UI.BTN_BG
	tabMoveBtn.TextColor3     = (tabName == "Movimiento") and UI.PANEL_BG or UI.TEXT_MAIN

	tabAimBtn.BackgroundColor3  = (tabName == "Autoapuntado") and UI.ACCENT or UI.BTN_BG
	tabAimBtn.TextColor3      = (tabName == "Autoapuntado") and UI.PANEL_BG or UI.TEXT_MAIN

	tabEggBtn.BackgroundColor3  = (tabName == "Robar Huevo") and UI.ACCENT or UI.BTN_BG
	tabEggBtn.TextColor3      = (tabName == "Robar Huevo") and UI.PANEL_BG or UI.TEXT_MAIN
end

tabMoveBtn.Activated:Connect(function() setActiveTab("Movimiento") end)
tabAimBtn.Activated:Connect(function() setActiveTab("Autoapuntado") end)
tabEggBtn.Activated:Connect(function() setActiveTab("Robar Huevo") end)

--------------------------------------------------------------------
-- Botón flotante "🎯 DISPARAR" + candado 🔒/🔓
--------------------------------------------------------------------
local shootHolder = create("Frame", {
	Name = "ContenedorDisparoAim",
	Size = UDim2.fromOffset(88, 88),
	Position = UDim2.new(0, 22, 0.58, 0),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 10,
}, gui)

local shootBtn = makeButton({
	Name = "BotonDisparoAim",
	Size = UDim2.fromOffset(72, 72),
	Position = UDim2.fromOffset(8, 12),
	BackgroundColor3 = UI.FIRE_RED,
	Text = "🎯\nDISPARAR",
	TextSize = 11,
	ZIndex = 10,
}, shootHolder)
addCorner(shootBtn, UDim.new(1, 0))
local shootStroke = addStroke(shootBtn, UI.TEXT_MAIN, 2)

local pinBtn = makeButton({
	Name = "CandadoDisparo",
	Size = UDim2.fromOffset(28, 28),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -2, 0, 0),
	BackgroundColor3 = UI.PANEL_BG,
	Text = "🔒",
	TextSize = 13,
	ZIndex = 12,
}, shootHolder)
addCorner(pinBtn, UDim.new(1, 0))
addStroke(pinBtn, UI.ON_COLOR, 1.5)

local function refreshPinUI()
	if state.shootButtonLocked then
		pinBtn.Text = "🔒"
		pinBtn.BackgroundColor3 = UI.ON_COLOR
		pinToggleRowBtn.Text = "Botón: 🔒 Fijo"
		pinToggleRowBtn.BackgroundColor3 = UI.ON_COLOR
		shootStroke.Color = UI.TEXT_MAIN
	else
		pinBtn.Text = "🔓"
		pinBtn.BackgroundColor3 = UI.ACCENT
		pinToggleRowBtn.Text = "Botón: 🔓 Mover"
		pinToggleRowBtn.BackgroundColor3 = UI.ACCENT
		shootStroke.Color = UI.ACCENT
	end
end

local function refreshAimUI()
	local isDuels = (state.aimMode == "Duels")

	aimToggle.Text = state.aimOn and "ON" or "OFF"
	aimToggle.BackgroundColor3 = state.aimOn and UI.ON_COLOR or UI.OFF_COLOR
	aimPill.Text = state.aimOn and (isDuels and "DUELS ON" or "ALL ON") or "AIM OFF"
	aimPill.BackgroundColor3 = state.aimOn and (isDuels and UI.DUELS_C or UI.ON_COLOR) or UI.OFF_COLOR

	modeAllBtn.BackgroundColor3 = (not isDuels) and UI.ACCENT or UI.BTN_BG
	modeAllBtn.TextColor3 = (not isDuels) and UI.PANEL_BG or UI.TEXT_MAIN

	modeDuelsBtn.BackgroundColor3 = isDuels and UI.DUELS_C or UI.BTN_BG
	modeDuelsBtn.TextColor3 = isDuels and UI.PANEL_BG or UI.TEXT_MAIN

	partBtn.Text = state.aimPart == "Cabeza" and "🎯 Zona: Cabeza" or "🛡️ Zona: Cuerpo"
	partBtn.BackgroundColor3 = state.aimPart == "Cabeza" and UI.BTN_BG or UI.ACCENT
	partBtn.TextColor3 = state.aimPart == "Cabeza" and UI.TEXT_MAIN or UI.PANEL_BG

	antennaBtn.Text = state.antennaOn and "📡 Antena: ON" or "📡 Antena: OFF"
	antennaBtn.BackgroundColor3 = state.antennaOn and UI.ON_COLOR or UI.BTN_BG

	tapShotBtn.Text = state.tapScreenShotOn and "👆 Tocar Pant.: ON" or "👆 Tocar Pant.: OFF"
	tapShotBtn.BackgroundColor3 = state.tapScreenShotOn and UI.ON_COLOR or UI.BTN_BG

	shootHolder.Visible = state.aimOn
	refreshPinUI()

	if state.aimOn then
		targetStatusLbl.Text = state.aimMode .. " · 1 tiro directo al tocar cuando el arma esté lista"
	else
		targetStatusLbl.Text = "Activa ON para que al tocar pantalla apunte y dispare al rival"
	end
end

local function toggleShootButtonLock()
	state.shootButtonLocked = not state.shootButtonLocked
	refreshAimUI()
end

pinBtn.Activated:Connect(toggleShootButtonLock)
pinToggleRowBtn.Activated:Connect(toggleShootButtonLock)

aimToggle.Activated:Connect(function()
	state.aimOn = not state.aimOn
	refreshAimUI()
end)

modeAllBtn.Activated:Connect(function()
	state.aimMode = "Todo Juego"
	refreshAimUI()
end)

modeDuelsBtn.Activated:Connect(function()
	state.aimMode = "Duels"
	refreshAimUI()
end)

partBtn.Activated:Connect(function()
	state.aimPart = (state.aimPart == "Cuerpo") and "Cabeza" or "Cuerpo"
	refreshAimUI()
end)

antennaBtn.Activated:Connect(function()
	state.antennaOn = not state.antennaOn
	refreshAimUI()
end)

tapShotBtn.Activated:Connect(function()
	state.tapScreenShotOn = not state.tapScreenShotOn
	refreshAimUI()
end)

refreshAimUI()
setActiveTab("Movimiento")

--------------------------------------------------------------------
-- Lógica de Robar Huevo
--------------------------------------------------------------------
local function refreshHomeUI()
	saveLocBtn.BackgroundColor3 = state.homeCFrame and UI.ON_COLOR or UI.PANEL_BG
	saveLocBtn.TextColor3 = UI.TEXT_MAIN
	autoReturnBtn.Text = state.returnOnEgg and "Auto↩: ON" or "Auto↩: OFF"
	autoReturnBtn.BackgroundColor3 = state.returnOnEgg and UI.ON_COLOR or UI.OFF_COLOR
	if state.selectedEggTitle then
		tpEggActionBtn.Text = "⚡ Teletransportar · " .. state.selectedEggTitle
	else
		tpEggActionBtn.Text = "⚡ Teletransportarse"
	end
end

saveLocBtn.Activated:Connect(function()
	if saveHomePoint() then
		refreshHomeUI()
		saveLocBtn.Text = "📍 Guardada ✓"
		task.delay(1.1, function()
			if saveLocBtn and saveLocBtn.Parent then
				saveLocBtn.Text = "📍 Guardar ubicación"
			end
		end)
	end
end)

autoReturnBtn.Activated:Connect(function()
	state.returnOnEgg = not state.returnOnEgg
	if not state.returnOnEgg then state.watchingEgg = false end
	refreshHomeUI()
end)
refreshHomeUI()

local function getTargetCFrame(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("BasePart") then return obj.CFrame
	elseif obj:IsA("Model") then return obj:GetPivot() end
	return nil
end

local function collectLabels(obj)
	local texts = {}
	local scope = obj:FindFirstChild("Info") or obj
	for _, d in ipairs(scope:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text ~= "" then
			local clean = string.gsub(d.Text, "^%s*(.-)%s*$", "%1")
			if clean ~= "" and not table.find(texts, clean) then
				table.insert(texts, clean)
			end
		end
	end
	return texts
end

local function eggDisplayInfo(obj, index)
	local labels = collectLabels(obj)
	local attrName = obj:GetAttribute("EggName") or obj:GetAttribute("Type") or obj:GetAttribute("Class")
	local idx = obj:GetAttribute("Rarity")
	local rarityEntry = Config and Config.Rarities and idx and Config.Rarities[idx]

	local title
	if rarityEntry and rarityEntry.name then
		title = rarityEntry.name
	elseif typeof(attrName) == "string" and attrName ~= "" then
		title = attrName
	elseif labels[1] and string.lower(labels[1]) ~= "huevo" and string.lower(labels[1]) ~= "egg" then
		title = labels[1]
	elseif obj.Parent and obj.Parent ~= workspace and not string.find(string.lower(obj.Parent.Name), "egg") and not string.find(string.lower(obj.Parent.Name), "huevo") then
		title = obj.Parent.Name
	elseif string.lower(obj.Name) ~= "huevo" and string.lower(obj.Name) ~= "egg" and string.lower(obj.Name) ~= "part" then
		title = obj.Name
	else
		title = "Huevo #" .. tostring(index)
	end

	local lowerTitle = string.lower(title)
	if not string.find(lowerTitle, "^huevo") and not string.find(lowerTitle, "^egg") then
		title = "Huevo " .. title
	end

	local color = (rarityEntry and rarityEntry.color) or UI.TEXT_MAIN
	local habitat = obj:GetAttribute("Habitat")
	local sub = labels[2] or (labels[1] ~= title and labels[1]) or ""
	if habitat then
		sub = (sub ~= "" and (sub .. "  ·  ") or "") .. "Hábitat " .. tostring(habitat)
	end
	if sub == "" then
		sub = "Tocar para teletransportarse"
	end

	return title, color, sub, (typeof(idx) == "number" and idx or 0)
end

local function looksLikeEggInstance(inst)
	local lower = string.lower(inst.Name)
	if string.find(lower, "egg") or string.find(lower, "huevo") then return true end
	for attrName, _ in pairs(inst:GetAttributes()) do
		local aLower = string.lower(attrName)
		if string.find(aLower, "egg") or string.find(aLower, "huevo") then return true end
	end
	return false
end

local function beginEggReturnWatch(eggObj)
	if not state.returnOnEgg then return end
	state.watchingEgg = true

	local startTick = os.clock()
	local backpack = player:FindFirstChildOfClass("Backpack")
	local initialTools = {}

	local function snapshotTools(container)
		if not container then return end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") then initialTools[item] = true end
		end
	end
	snapshotTools(backpack)
	snapshotTools(player.Character)

	local function hasNewEggTool()
		for _, container in ipairs({ backpack, player.Character }) do
			if container then
				for _, item in ipairs(container:GetChildren()) do
					if item:IsA("Tool") and not initialTools[item] and looksLikeEggInstance(item) then
						return true
					end
				end
			end
		end
		return false
	end

	local function hasEggAttributeOrValue()
		local char = player.Character
		if char then
			for attrName, attrVal in pairs(char:GetAttributes()) do
				local l = string.lower(attrName)
				if (string.find(l, "egg") or string.find(l, "huevo")) and attrVal then
					return true
				end
			end
		end
		return false
	end

	task.spawn(function()
		while state.watchingEgg and state.returnOnEgg and (os.clock() - startTick) < 25 do
			task.wait(0.25)
			if not state.watchingEgg or not state.returnOnEgg then break end
			local eggGone = (not eggObj or not eggObj.Parent or not eggObj:IsDescendantOf(workspace))
			if hasNewEggTool() or hasEggAttributeOrValue() or (eggGone and (os.clock() - startTick) > 0.8) then
				returnToHome()
				break
			end
		end
		state.watchingEgg = false
	end)
end

local function teleportToEgg(obj, titleText)
	local root = rootPart()
	local cf = getTargetCFrame(obj)
	if not root or not cf then return false end
	state.selectedEggObj = obj
	if titleText then state.selectedEggTitle = titleText end
	refreshHomeUI()
	if not state.homeCFrame then
		state.homeCFrame = root.CFrame
		refreshHomeUI()
	end
	local pos = cf.Position + Vector3.new(4, 3, 0)
	teleportCFrame(CFrame.lookAt(pos, Vector3.new(cf.Position.X, pos.Y, cf.Position.Z)))
	beginEggReturnWatch(obj)
	return true
end

local function findEggsInWorkspace()
	local results, seen = {}, {}
	local function addCandidate(inst)
		if seen[inst] then return end
		if (inst:IsA("BasePart") or inst:IsA("Model")) and getTargetCFrame(inst) then
			seen[inst] = true
			table.insert(results, inst)
		end
	end

	for _, folderName in ipairs({ "Eggs", "Egg", "Huevos", "Huevo", "SpawnedEggs", "EggSpawns" }) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do addCandidate(child) end
		end
	end

	if #results == 0 then
		for _, desc in ipairs(workspace:GetDescendants()) do
			local lower = string.lower(desc.Name)
			if string.find(lower, "egg") or string.find(lower, "huevo") or desc:GetAttribute("Rarity") ~= nil then
				if desc:IsA("BasePart") or desc:IsA("Model") then
					addCandidate(desc)
				elseif desc.Parent and (desc.Parent:IsA("BasePart") or desc.Parent:IsA("Model")) then
					addCandidate(desc.Parent)
				end
			end
		end
	end
	return results
end

local function fillEggs()
	for _, c in ipairs(eggList:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end

	local rawEggs = findEggsInWorkspace()
	if #rawEggs == 0 then
		state.selectedEggObj = nil
		state.selectedEggTitle = nil
		refreshHomeUI()
		makeLabel({
			Size = UDim2.new(1, 0, 0, 46),
			Text = "No se detectaron huevos en el mapa.",
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, eggList)
		return
	end

	local entries = {}
	for i, egg in ipairs(rawEggs) do
		local title, color, sub, rarityRank = eggDisplayInfo(egg, i)
		table.insert(entries, { obj = egg, title = title, color = color, sub = sub, rank = rarityRank })
	end

	table.sort(entries, function(a, b)
		if a.rank ~= b.rank then return a.rank > b.rank end
		return a.title < b.title
	end)

	state.selectedEggObj = entries[1].obj
	state.selectedEggTitle = entries[1].title
	refreshHomeUI()

	for i, itemData in ipairs(entries) do
		local item = makeButton({
			Size = UDim2.new(1, -4, 0, 42),
			BackgroundColor3 = UI.CARD_BG,
			Text = "",
			LayoutOrder = i,
		}, eggList)
		addStroke(item, itemData.color, 1.3)
		makeLabel({
			Size = UDim2.new(1, -98, 0, 19),
			Position = UDim2.fromOffset(8, 3),
			Text = itemData.title,
			Font = Enum.Font.GothamBold,
			TextColor3 = itemData.color,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, item)
		makeLabel({
			Size = UDim2.new(1, -98, 0, 15),
			Position = UDim2.fromOffset(8, 22),
			Text = itemData.sub,
			TextSize = 11,
			TextColor3 = UI.TEXT_MUTED,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, item)

		local tpBtn = makeButton({
			Size = UDim2.fromOffset(84, 26),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -7, 0.5, 0),
			Text = "⚡ Teletransp.",
			TextSize = 10,
			BackgroundColor3 = UI.ACCENT,
			TextColor3 = UI.PANEL_BG,
		}, item)

		item.Activated:Connect(function()
			teleportToEgg(itemData.obj, itemData.title)
		end)
		tpBtn.Activated:Connect(function()
			teleportToEgg(itemData.obj, itemData.title)
		end)
	end
end

searchEggBtn.Activated:Connect(fillEggs)

tpEggActionBtn.Activated:Connect(function()
	if getTargetCFrame(state.selectedEggObj) then
		teleportToEgg(state.selectedEggObj, state.selectedEggTitle)
	else
		fillEggs()
		if getTargetCFrame(state.selectedEggObj) then
			teleportToEgg(state.selectedEggObj, state.selectedEggTitle)
		end
	end
end)

--------------------------------------------------------------------
-- Filtro estricto de compañeros
--------------------------------------------------------------------
local TEAM_ATTR_KEYS = { "Team", "TeamId", "TeamName", "TeamColor", "Squad", "Group", "Side", "Faction", "Party" }

local function hasAllyKeyword(str)
	if typeof(str) ~= "string" or str == "" then return false end
	local l = string.lower(str)
	return string.find(l, "ally") ~= nil
		or string.find(l, "friend") ~= nil
		or string.find(l, "aliado") ~= nil
		or string.find(l, "compa") ~= nil
		or string.find(l, "teammate") ~= nil
		or string.find(l, "friendly") ~= nil
		or string.find(l, "squad") ~= nil
end

local function collectTeamTags(inst)
	local tags = {}
	if not inst then return tags end
	for _, key in ipairs(TEAM_ATTR_KEYS) do
		local val = inst:GetAttribute(key)
		if val ~= nil and tostring(val) ~= "" then
			tags[tostring(val)] = true
		end
	end
	if inst:IsA("Player") then
		if inst.Team then tags[inst.Team.Name] = true end
		if inst.TeamColor and inst.TeamColor ~= BrickColor.new("White") then
			tags[inst.TeamColor.Name] = true
		end
	end
	return tags
end

local function sharesAnyTag(tagsA, tagsB)
	for k, _ in pairs(tagsA) do
		if tagsB[k] then return true end
	end
	return false
end

local function isSameTeamPlayer(otherPlayer)
	if not otherPlayer or otherPlayer == player then return true end
	if player.Team and otherPlayer.Team and player.Team == otherPlayer.Team then
		return true
	end
	if player.TeamColor and otherPlayer.TeamColor
		and player.TeamColor ~= BrickColor.new("White")
		and otherPlayer.TeamColor ~= BrickColor.new("White")
		and player.TeamColor == otherPlayer.TeamColor then
		return true
	end
	local myTags = collectTeamTags(player)
	if player.Character then
		for k, _ in pairs(collectTeamTags(player.Character)) do myTags[k] = true end
	end
	local otherTags = collectTeamTags(otherPlayer)
	if otherPlayer.Character then
		for k, _ in pairs(collectTeamTags(otherPlayer.Character)) do otherTags[k] = true end
	end
	return sharesAnyTag(myTags, otherTags)
end

local function isAllyInstance(inst)
	if not inst or inst == player.Character then return true end
	local myTags = collectTeamTags(player)
	if player.Character then
		for k, _ in pairs(collectTeamTags(player.Character)) do myTags[k] = true end
	end

	local curr = inst
	while curr and curr ~= workspace do
		if hasAllyKeyword(curr.Name) then return true end
		if curr:GetAttribute("Ally") == true
			or curr:GetAttribute("Friendly") == true
			or curr:GetAttribute("Teammate") == true
			or curr:GetAttribute("IsAlly") == true then
			return true
		end
		if sharesAnyTag(myTags, collectTeamTags(curr)) then
			return true
		end
		curr = curr.Parent
	end
	return false
end

local function cleanTargetName(rawName, isPlayer)
	if typeof(rawName) == "string" and rawName ~= "" then
		return rawName
	end
	return isPlayer and "Rival" or "Objetivo"
end

local function getAimPointForModel(model)
	if not model or isAllyInstance(model) then return nil, nil end
	if state.aimPart == "Cabeza" then
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then return head, head.Position end
	end
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if torso and torso:IsA("BasePart") then
		return torso, torso.Position + Vector3.new(0, 0.25, 0)
	end
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then return head, head.Position end
	return nil, nil
end

local function rivalCandidates(originPos, maxDist, mode)
	local out, seenModels = {}, {}
	local isDuels = (mode == "Duels")

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and not isSameTeamPlayer(p) then
			local c = p.Character
			if c and not isAllyInstance(c) then
				local r = c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart
				local h = c:FindFirstChildOfClass("Humanoid")
				local part, pos = getAimPointForModel(c)
				if r and h and h.Health > 0 and part and pos then
					local d = (pos - originPos).Magnitude
					if d <= maxDist then
						seenModels[c] = true
						local labelName = cleanTargetName(p.DisplayName ~= "" and p.DisplayName or p.Name, true)
						table.insert(out, {
							model = c,
							root = r,
							aimPart = part,
							aimPos = pos,
							name = isDuels and ("⚔️ " .. labelName) or labelName,
							player = p,
							dist = d,
							priority = isDuels and 0 or 1,
						})
					end
				end
			end
		end
	end

	if not isDuels or #out == 0 then
		for _, desc in ipairs(workspace:GetDescendants()) do
			if desc:IsA("Humanoid") and desc.Health > 0 then
				local m = desc.Parent
				if m and m:IsA("Model") and not seenModels[m] and m ~= player.Character and not isAllyInstance(m) then
					local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
					local part, pos = getAimPointForModel(m)
					if r and part and pos then
						local d = (pos - originPos).Magnitude
						if d <= maxDist then
							seenModels[m] = true
							local npcName = cleanTargetName(m.Name, false)
							table.insert(out, {
								model = m,
								root = r,
								aimPart = part,
								aimPos = pos,
								name = isDuels and ("⚔️ " .. npcName) or npcName,
								player = nil,
								dist = d,
								priority = 2,
							})
						end
					end
				end
			end
		end
	end

	table.sort(out, function(a, b)
		if a.priority ~= b.priority then return a.priority < b.priority end
		return a.dist < b.dist
	end)
	return out
end

--------------------------------------------------------------------
-- Antena y marcador punteado limpio
--------------------------------------------------------------------
local antennaLayer = create("Frame", {
	Name = "Antenitas",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 2,
}, gui)

local tracerPool = {}
local function getTracer(idx)
	local entry = tracerPool[idx]
	if entry then return entry end
	local line = create("Frame", {
		Size = UDim2.fromOffset(2, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.ANTENNA_C,
		BorderSizePixel = 0,
		BackgroundTransparency = 0.2,
		Visible = false,
	}, antennaLayer)
	local dot = create("Frame", {
		Size = UDim2.fromOffset(8, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.FIRE_RED,
		BorderSizePixel = 0,
		Visible = false,
	}, antennaLayer)
	addCorner(dot, UDim.new(1, 0))
	local tag = makeLabel({
		Size = UDim2.fromOffset(136, 14),
		AnchorPoint = Vector2.new(0.5, 1),
		TextSize = 10,
		Font = Enum.Font.GothamBold,
		TextColor3 = UI.ANTENNA_C,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.3,
		Visible = false,
	}, antennaLayer)
	entry = { line = line, dot = dot, tag = tag }
	tracerPool[idx] = entry
	return entry
end

local function hideAllTracers()
	antennaLayer.Visible = false
	for _, entry in ipairs(tracerPool) do
		entry.line.Visible = false
		entry.dot.Visible = false
		entry.tag.Visible = false
	end
end

local function updateAntennas(cam, rivalList, activePart)
	if not state.antennaOn or not cam then
		hideAllTracers()
		return
	end
	antennaLayer.Visible = true
	local screenSize = cam.ViewportSize
	local origin2D = Vector2.new(screenSize.X * 0.5, screenSize.Y * 0.85)
	local maxCount = math.max(#tracerPool, #rivalList)
	local modeTag = (state.aimMode == "Duels") and "[Duel] " or "[All] "

	for i = 1, maxCount do
		local entry = getTracer(i)
		local obj = rivalList[i]
		if not obj then
			entry.line.Visible = false
			entry.dot.Visible = false
			entry.tag.Visible = false
		else
			local scr, onScreen = cam:WorldToViewportPoint(obj.aimPos)
			if not onScreen or scr.Z <= 0 then
				entry.line.Visible = false
				entry.dot.Visible = false
				entry.tag.Visible = false
			else
				local target2D = Vector2.new(scr.X, scr.Y)
				local delta = target2D - origin2D
				local distPx = delta.Magnitude
				local isLocked = (activePart == obj.aimPart)
				local col = isLocked and UI.FIRE_RED or ((state.aimMode == "Duels") and UI.DUELS_C or UI.ANTENNA_C)

				entry.dot.Visible = true
				entry.dot.Position = UDim2.fromOffset(target2D.X, target2D.Y)
				entry.dot.BackgroundColor3 = col
				entry.dot.Size = UDim2.fromOffset(isLocked and 11 or 7, isLocked and 11 or 7)

				if distPx < 4 then
					entry.line.Visible = false
				else
					entry.line.Visible = true
					entry.line.BackgroundColor3 = col
					entry.line.Size = UDim2.fromOffset(distPx, isLocked and 2.5 or 1.5)
					entry.line.Position = UDim2.fromOffset((origin2D.X + target2D.X) * 0.5, (origin2D.Y + target2D.Y) * 0.5)
					entry.line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
				end

				entry.tag.Visible = true
				entry.tag.TextColor3 = col
				entry.tag.Position = UDim2.fromOffset(target2D.X, math.max(16, target2D.Y - 10))
				entry.tag.Text = modeTag .. obj.name .. " " .. math.floor(obj.dist) .. "m"
			end
		end
	end
end

--------------------------------------------------------------------
-- 1 tiro directo al rival cuando esté lista el arma
--------------------------------------------------------------------
local function ensureEquippedWeapon()
	local c = player.Character
	if not c then return nil end
	for _, t in ipairs(c:GetChildren()) do
		if t:IsA("Tool") then return t end
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local hum = c:FindFirstChildOfClass("Humanoid")
	if backpack and hum then
		for _, t in ipairs(backpack:GetChildren()) do
			if t:IsA("Tool") then
				pcall(function() hum:EquipTool(t) end)
				return t
			end
		end
	end
	return nil
end

local pulseUntil = 0
local currentAimedPart = nil

local function activeAimDistance()
	return (state.aimMode == "Duels") and CFG.AIM_MAX_DISTANCE_DUELS or CFG.AIM_MAX_DISTANCE_ALL
end

local function fireSingleDirectShot()
	local root = rootPart()
	local cam = workspace.CurrentCamera
	if not root then return end

	local originPos = (cam and cam.CFrame.Position) or (root.Position + Vector3.new(0, 1.5, 0))
	local rivals = rivalCandidates(originPos, activeAimDistance(), state.aimMode)
	local closest = rivals[1]

	if not closest then
		currentAimedPart = nil
		targetStatusLbl.Text = state.aimMode .. " · Sin rival cerca · Sigue moviéndote"
		return
	end

	if cam then
		currentAimedPart = closest.aimPart
		pulseUntil = os.clock() + CFG.SNAP_PULSE_DURATION
		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, closest.aimPos)
	end

	local tool = ensureEquippedWeapon()
	if tool then
		pcall(function() tool:Activate() end)
	end

	targetStatusLbl.Text = "🎯 1 tiro a " .. closest.name .. " (" .. state.aimPart .. ")"
end

local function isPointInsideGui(pos2D, guiObj)
	if not guiObj or not guiObj.Visible then return false end
	local topLeft = guiObj.AbsolutePosition
	local size = guiObj.AbsoluteSize
	return pos2D.X >= topLeft.X and pos2D.X <= (topLeft.X + size.X)
		and pos2D.Y >= topLeft.Y and pos2D.Y <= (topLeft.Y + size.Y)
end

local function isTouchOnOwnControls(pos2D)
	if isPointInsideGui(pos2D, main) then return true end
	if isPointInsideGui(pos2D, bubble) then return true end
	if isPointInsideGui(pos2D, shootHolder) then return true end
	return false
end

local function isTouchOnJoystickZone(pos2D)
	local scr = gui.AbsoluteSize
	return pos2D.X <= (scr.X * 0.34) and pos2D.Y >= (scr.Y * 0.45)
end

UIS.TouchStarted:Connect(function(touch, gameProcessed)
	if not state.aimOn or not state.tapScreenShotOn then return end
	if touch.UserInputType ~= Enum.UserInputType.Touch then return end
	local pos2D = touch.Position
	if isTouchOnOwnControls(pos2D) or isTouchOnJoystickZone(pos2D) then return end

	fireSingleDirectShot()
end)

local function updateLoop()
	local root = rootPart()
	local cam = workspace.CurrentCamera
	if not root or not cam then
		hideAllTracers()
		return
	end

	local antennaCandidates = rivalCandidates(cam.CFrame.Position, CFG.ANTENNA_MAX_DISTANCE, state.aimMode)
	if os.clock() > pulseUntil then
		currentAimedPart = nil
	end
	updateAntennas(cam, antennaCandidates, currentAimedPart)
end

pcall(function() RunService:UnbindFromRenderStep(CFG.BIND_NAME) end)
RunService:BindToRenderStep(CFG.BIND_NAME, Enum.RenderPriority.Camera.Value + 1, updateLoop)

--------------------------------------------------------------------
-- Burbuja y arrastre táctil Android
--------------------------------------------------------------------
local bubble = makeButton({
	Name = "Burbuja",
	Size = UDim2.fromOffset(56, 56),
	BackgroundColor3 = UI.PANEL_BG,
	Text = "⚡",
	TextSize = 24,
	TextColor3 = UI.ACCENT,
	AutoButtonColor = false,
	Visible = false,
}, gui)
addCorner(bubble, UDim.new(1, 0))
addStroke(bubble, UI.ACCENT, 1.8)

local function clampPos(obj, x, y)
	local screen = gui.AbsoluteSize
	local w, h = obj.Size.X.Offset, obj.Size.Y.Offset
	return math.clamp(x, 0, math.max(0, screen.X - w)),
	       math.clamp(y, 0, math.max(0, screen.Y - h))
end

local function makeDraggable(handle, target, onTap, isLockedFn)
	local dragging, moved = false, false
	local dragInput, startInput, startPos

	handle.InputBegan:Connect(function(input)
		if isLockedFn and isLockedFn() then return end
		if input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragInput = input
			startInput = input.Position
			startPos = target.AbsolutePosition
		end
	end)

	UIS.InputChanged:Connect(function(input)
		if not dragging or input ~= dragInput then return end
		if isLockedFn and isLockedFn() then
			dragging = false
			return
		end
		local delta = input.Position - startInput
		if not moved and delta.Magnitude < 8 then return end
		moved = true
		local x, y = clampPos(target, startPos.X + delta.X, startPos.Y + delta.Y)
		target.Position = UDim2.fromOffset(x, y)
	end)

	UIS.InputEnded:Connect(function(input)
		if not dragging or input ~= dragInput then return end
		dragging = false
		if not moved and onTap then onTap() end
	end)
end

makeDraggable(header, main)
makeDraggable(shootBtn, shootHolder, fireSingleDirectShot, function()
	return state.shootButtonLocked
end)
shootBtn.Activated:Connect(function()
	if state.shootButtonLocked then
		fireSingleDirectShot()
	end
end)

makeDraggable(bubble, bubble, function()
	local x, y = clampPos(main, bubble.AbsolutePosition.X, bubble.AbsolutePosition.Y)
	main.Position = UDim2.fromOffset(x, y)
	bubble.Visible = false
	main.Visible = true
end)

minBtn.Activated:Connect(function()
	local x, y = clampPos(bubble, main.AbsolutePosition.X, main.AbsolutePosition.Y)
	bubble.Position = UDim2.fromOffset(x, y)
	main.Visible = false
	bubble.Visible = true
end)
