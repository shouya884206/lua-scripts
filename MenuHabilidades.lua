-- MenuHabilidades.lua (Autoapuntado restaurado + Cuadrito/Línea anclados + Colores editables + 24h)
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
	AIM_MAX_DISTANCE_ALL = 350,
	AIM_MAX_DISTANCE_DUELS = 380,
	ANTENNA_MAX_DISTANCE = 260,
	AIM_CAPTURE_RADIUS_PX = 280,
	AIM_SMOOTH_MIN = 0.45,
	AIM_SMOOTH_MAX = 0.98,
	PAN_DRAG_THRESHOLD = 22,
	PAN_COOLDOWN_SECONDS = 0.10,
	REQUIRE_VISIBLE_FOR_AIM = true,
	BIND_RENDER = "MenuHabilidades_RenderLoop",
	BIND_HEARTBEAT = "MenuHabilidades_HeartbeatAim",
	-- Contraseña y ventana de 24h desde la primera activación
	PASSWORD = "RODSER-NUEVA-24H",
	VALID_SECONDS = 86400,
	TIMER_FILE = "RodserMenu_FirstActivation_v1.txt",
}

local UI = {
	PANEL_BG   = Color3.fromRGB(14, 17, 27),
	CARD_BG    = Color3.fromRGB(24, 28, 43),
	BTN_BG     = Color3.fromRGB(38, 44, 66),
	ACCENT     = Color3.fromRGB(0, 210, 255),
	DUELS_C    = Color3.fromRGB(255, 145, 45),
	BOX_COLOR  = Color3.fromRGB(255, 65, 220),
	ON_COLOR   = Color3.fromRGB(0, 195, 115),
	OFF_COLOR  = Color3.fromRGB(165, 52, 65),
	FIRE_RED   = Color3.fromRGB(245, 58, 72),
	ANTENNA_C  = Color3.fromRGB(255, 210, 50),
	TEXT_MAIN  = Color3.fromRGB(245, 248, 255),
	TEXT_MUTED = Color3.fromRGB(168, 178, 205),
}

local LINE_PALETTE = {
	{ name = "Naranja",  color = Color3.fromRGB(255, 145, 45) },
	{ name = "Amarillo", color = Color3.fromRGB(255, 210, 50) },
	{ name = "Cian",     color = Color3.fromRGB(0, 225, 255) },
	{ name = "Lima",     color = Color3.fromRGB(70, 245, 125) },
	{ name = "Rojo",     color = Color3.fromRGB(255, 65, 85) },
	{ name = "Blanco",   color = Color3.fromRGB(245, 248, 255) },
}

local BOX_PALETTE = {
	{ name = "Magenta",  color = Color3.fromRGB(255, 65, 220) },
	{ name = "Cian",     color = Color3.fromRGB(0, 225, 255) },
	{ name = "Lima",     color = Color3.fromRGB(70, 245, 125) },
	{ name = "Ámbar",    color = Color3.fromRGB(255, 185, 45) },
	{ name = "Rojo",     color = Color3.fromRGB(255, 65, 85) },
	{ name = Color3.fromRGB(245, 248, 255) },
}

local function nowUnix()
	local ok, dt = pcall(function()
		return DateTime.now().UnixTimestamp
	end)
	if ok and type(dt) == "number" and dt > 0 then
		return dt
	end
	return os.time()
end

local function loadSavedActivationTime()
	local saved = nil
	pcall(function()
		if type(isfile) == "function" and type(readfile) == "function" then
			if isfile(CFG.TIMER_FILE) then
				local raw = readfile(CFG.TIMER_FILE)
				if type(raw) == "string" then
					local passPart, tsPart = string.match(raw, "^(.-)|(%d+)$")
					if passPart == CFG.PASSWORD and tonumber(tsPart) then
						saved = tonumber(tsPart)
					end
				end
			end
		end
	end)
	return saved
end

local function saveActivationTime(ts)
	pcall(function()
		if type(writefile) == "function" then
			writefile(CFG.TIMER_FILE, CFG.PASSWORD .. "|" .. tostring(math.floor(ts)))
		end
	end)
end

local state = {
	activeTab = "Movimiento",
	speedOn = false, speed = 36,
	jumpOn  = false, jump  = 140,
	aimOn   = false,
	aimMode = "Duels", -- "Todo Juego" | "Duels"
	aimPart = "Cuerpo",
	aimSmoothPct = 65,
	antennaOn = false,
	lineColorIdx = 1,
	boxColorIdx = 1,
	homeCFrame = nil,
	selectedEggObj = nil,
	selectedEggTitle = nil,
	returnOnEgg = true,
	watchingEgg = false,
	unlocked = false,
	expired = false,
	firstActivatedAt = loadSavedActivationTime(),
}

local function currentLineColorEntry()
	return LINE_PALETTE[state.lineColorIdx] or LINE_PALETTE[1]
end

local function currentBoxColorEntry()
	return BOX_PALETTE[state.boxColorIdx] or BOX_PALETTE[1]
end

local function getExpiresAt()
	if not state.firstActivatedAt then
		return nil
	end
	return state.firstActivatedAt + (CFG.VALID_SECONDS or 86400)
end

local function isExpiredNow()
	local exp = getExpiresAt()
	if not exp then
		return false
	end
	return nowUnix() >= exp
end

--------------------------------------------------------------------
-- Personaje y teletransporte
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
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, btn)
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

local function formatRemaining(sec)
	local s = math.max(0, math.floor(sec))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local seg = s % 60
	return string.format("%02dh %02dm %02ds", h, m, seg)
end

--------------------------------------------------------------------
-- Ventana principal + Pantalla de Contraseña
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

local function clampFramePos(frameObj, x, y)
	local screen = gui.AbsoluteSize
	local w = frameObj.AbsoluteSize.X > 0 and frameObj.AbsoluteSize.X or frameObj.Size.X.Offset
	local h = frameObj.AbsoluteSize.Y > 0 and frameObj.AbsoluteSize.Y or frameObj.Size.Y.Offset
	return math.clamp(x, 6, math.max(6, screen.X - w - 6)),
	       math.clamp(y, 6, math.max(6, screen.Y - h - 6))
end

local screenW = math.max(320, gui.AbsoluteSize.X)
local screenH = math.max(240, gui.AbsoluteSize.Y)
local panelW = math.clamp(math.floor(screenW * 0.56), 360, 480)
local panelH = math.clamp(math.floor(screenH * 0.80), 260, 410)
local startX = math.clamp(math.floor((screenW - panelW) * 0.5), 8, math.max(8, screenW - panelW - 8))
local startY = math.clamp(56, 8, math.max(8, screenH - panelH - 8))

local main = create("Frame", {
	Name = "Menu",
	Size = UDim2.fromOffset(panelW, panelH),
	Position = UDim2.fromOffset(startX, startY),
	BackgroundColor3 = UI.PANEL_BG,
	Active = true,
	Visible = false,
	ZIndex = 10,
}, gui)
create("UICorner", { CornerRadius = UDim.new(0, 14) }, main)
addStroke(main, UI.ACCENT, 1.8)

local passCard = create("Frame", {
	Name = "PasswordGate",
	Size = UDim2.fromOffset(330, 180),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = UI.PANEL_BG,
	Active = true,
	Visible = true,
	ZIndex = 50,
}, gui)
create("UICorner", { CornerRadius = UDim.new(0, 14) }, passCard)
addStroke(passCard, UI.ACCENT, 1.8)

makeLabel({
	Size = UDim2.new(1, -24, 0, 26),
	Position = UDim2.fromOffset(12, 10),
	Text = "🔒 Contraseña de acceso",
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	ZIndex = 51,
}, passCard)

makeLabel({
	Size = UDim2.new(1, -24, 0, 28),
	Position = UDim2.fromOffset(12, 36),
	Text = "Corre 24h desde tu 1ra activación (sigue contando fuera del juego).",
	TextSize = 11,
	TextColor3 = UI.TEXT_MUTED,
	TextWrapped = true,
	ZIndex = 51,
}, passCard)

local passBox = create("TextBox", {
	Size = UDim2.new(1, -24, 0, 36),
	Position = UDim2.fromOffset(12, 68),
	BackgroundColor3 = UI.CARD_BG,
	PlaceholderText = "Escribe la contraseña...",
	PlaceholderColor3 = UI.TEXT_MUTED,
	ClearTextOnFocus = false,
	TextEditable = true,
	Text = "",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = UI.ACCENT,
	ZIndex = 51,
}, passCard)
create("UICorner", { CornerRadius = UDim.new(0, 8) }, passBox)
addStroke(passBox, UI.BTN_BG, 1)

local passMsgLbl = makeLabel({
	Size = UDim2.new(1, -24, 0, 20),
	Position = UDim2.fromOffset(12, 107),
	Text = "",
	TextSize = 11,
	TextColor3 = UI.FIRE_RED,
	ZIndex = 51,
}, passCard)

local passBtn = makeButton({
	Size = UDim2.new(1, -24, 0, 34),
	Position = UDim2.fromOffset(12, 132),
	Text = "🔓 Confirmar",
	TextSize = 12,
	BackgroundColor3 = UI.ACCENT,
	TextColor3 = UI.PANEL_BG,
	ZIndex = 51,
}, passCard)

local header = create("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 42),
	BackgroundColor3 = UI.CARD_BG,
	Active = true,
	ZIndex = 11,
}, main)
create("UICorner", { CornerRadius = UDim.new(0, 14) }, header)

makeLabel({
	Size = UDim2.new(1, -235, 1, 0),
	Position = UDim2.fromOffset(12, 0),
	Text = "⚡ Habilidades · Duels",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	ZIndex = 12,
}, header)

local passTimerPill = makeLabel({
	Size = UDim2.fromOffset(102, 20),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -130, 0.5, 0),
	BackgroundTransparency = 0,
	BackgroundColor3 = UI.BTN_BG,
	Text = "⏳ 24h 00m 00s",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = UI.ON_COLOR,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 12,
}, header)
create("UICorner", { CornerRadius = UDim.new(1, 0) }, passTimerPill)

local aimPill = makeLabel({
	Size = UDim2.fromOffset(72, 20),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -52, 0.5, 0),
	BackgroundTransparency = 0,
	BackgroundColor3 = UI.OFF_COLOR,
	Text = "AIM OFF",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 12,
}, header)
create("UICorner", { CornerRadius = UDim.new(1, 0) }, aimPill)

local minBtn = makeButton({
	Name = "MinBtn",
	Size = UDim2.fromOffset(36, 30),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Text = "–",
	TextSize = 20,
	BackgroundColor3 = UI.BTN_BG,
	AutoButtonColor = true,
	ZIndex = 30,
}, header)
addStroke(minBtn, UI.ACCENT, 1)

local tabBar = create("Frame", {
	Name = "TopTabs",
	Size = UDim2.new(1, -14, 0, 32),
	Position = UDim2.fromOffset(7, 47),
	BackgroundColor3 = UI.CARD_BG,
	ZIndex = 11,
}, main)
create("UICorner", { CornerRadius = UDim.new(0, 9) }, tabBar)
addStroke(tabBar, UI.BTN_BG, 1)

local tabMoveBtn = makeButton({
	Size = UDim2.new(0.31, -3, 1, -6),
	Position = UDim2.fromOffset(3, 3),
	Text = "🏃 Movimiento",
	TextSize = 11,
	ZIndex = 12,
}, tabBar)

local tabAimBtn = makeButton({
	Size = UDim2.new(0.36, -3, 1, -6),
	Position = UDim2.new(0.31, 1.5, 0, 3),
	Text = "🎯 Autoapuntado",
	TextSize = 11,
	ZIndex = 12,
}, tabBar)

local tabEggBtn = makeButton({
	Size = UDim2.new(0.33, -4.5, 1, -6),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -3, 0, 3),
	Text = "🥚 Robar Huevo",
	TextSize = 11,
	ZIndex = 12,
}, tabBar)

local contentArea = create("Frame", {
	Name = "ContentArea",
	Size = UDim2.new(1, -14, 1, -87),
	Position = UDim2.fromOffset(7, 83),
	BackgroundTransparency = 1,
	ZIndex = 11,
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
	ZIndex = 12,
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
		ZIndex = 12,
	}, panelMove)
	create("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
	addStroke(row, UI.BTN_BG, 1)

	makeLabel({
		Size = UDim2.new(1, -90, 0, 24),
		Position = UDim2.fromOffset(10, 5),
		Text = titleText,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		ZIndex = 13,
	}, row)

	local toggle = makeButton({
		Size = UDim2.fromOffset(66, 22),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		TextSize = 11,
		ZIndex = 13,
	}, row)

	local minusBtn = makeButton({
		Size = UDim2.fromOffset(44, 30),
		Position = UDim2.fromOffset(10, 35),
		Text = "−",
		TextSize = 18,
		ZIndex = 13,
	}, row)

	local box = create("TextBox", {
		Size = UDim2.new(1, -124, 0, 30),
		Position = UDim2.fromOffset(62, 35),
		BackgroundColor3 = UI.PANEL_BG,
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = UI.ACCENT,
		ZIndex = 13,
	}, row)
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, box)

	local plusBtn = makeButton({
		Size = UDim2.fromOffset(44, 30),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 35),
		Text = "+",
		TextSize = 18,
		ZIndex = 13,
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
-- 2. INTERFAZ AUTOAPUNTADO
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
	ZIndex = 12,
}, contentArea)

create("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, panelAim)

local aimCard = create("Frame", {
	Size = UDim2.new(1, -4, 0, 226),
	BackgroundColor3 = UI.CARD_BG,
	LayoutOrder = 1,
	ZIndex = 12,
}, panelAim)
create("UICorner", { CornerRadius = UDim.new(0, 10) }, aimCard)
addStroke(aimCard, UI.BTN_BG, 1)

makeLabel({
	Size = UDim2.new(1, -90, 0, 22),
	Position = UDim2.fromOffset(10, 6),
	Text = "🎯 Cuerpo Visible, Cuadrito y Rayitas",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	ZIndex = 13,
}, aimCard)

local aimToggle = makeButton({
	Size = UDim2.fromOffset(64, 21),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 6),
	TextSize = 11,
	ZIndex = 13,
}, aimCard)

local modeAllBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 26),
	Position = UDim2.fromOffset(8, 32),
	Text = "🌐 Todo Juego",
	TextSize = 11,
	ZIndex = 13,
}, aimCard)

local modeDuelsBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 26),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 32),
	Text = "⚔️ Duels + Global",
	TextSize = 11,
	ZIndex = 13,
}, aimCard)

local partBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 26),
	Position = UDim2.fromOffset(8, 63),
	TextSize = 11,
	ZIndex = 13,
}, aimCard)

local antennaBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 26),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 63),
	TextSize = 11,
	ZIndex = 13,
}, aimCard)

local lineColorBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 26),
	Position = UDim2.fromOffset(8, 94),
	TextSize = 10,
	ZIndex = 13,
}, aimCard)

local boxColorBtn = makeButton({
	Size = UDim2.new(0.5, -11, 0, 26),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 94),
	TextSize = 10,
	ZIndex = 13,
}, aimCard)

local sliderRow = create("Frame", {
	Size = UDim2.new(1, -16, 0, 42),
	Position = UDim2.fromOffset(8, 126),
	BackgroundColor3 = UI.PANEL_BG,
	ZIndex = 13,
}, aimCard)
create("UICorner", { CornerRadius = UDim.new(0, 8) }, sliderRow)
addStroke(sliderRow, UI.BTN_BG, 1)

local sliderHeaderLbl = makeLabel({
	Size = UDim2.new(1, -12, 0, 15),
	Position = UDim2.fromOffset(8, 2),
	Text = "🎚️ Fijación: 65% (Firme)",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = UI.ACCENT,
	ZIndex = 14,
}, sliderRow)

local sliderTrack = create("Frame", {
	Size = UDim2.new(1, -16, 0, 13),
	Position = UDim2.fromOffset(8, 21),
	BackgroundColor3 = UI.BTN_BG,
	Active = true,
	ZIndex = 14,
}, sliderRow)
create("UICorner", { CornerRadius = UDim.new(1, 0) }, sliderTrack)

local sliderFill = create("Frame", {
	Size = UDim2.new(0.73, 0, 1, 0),
	BackgroundColor3 = UI.ACCENT,
	BorderSizePixel = 0,
	ZIndex = 15,
}, sliderTrack)
create("UICorner", { CornerRadius = UDim.new(1, 0) }, sliderFill)

local sliderKnob = create("Frame", {
	Size = UDim2.fromOffset(18, 18),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.73, 0, 0.5, 0),
	BackgroundColor3 = UI.TEXT_MAIN,
	BorderSizePixel = 0,
	ZIndex = 16,
}, sliderTrack)
create("UICorner", { CornerRadius = UDim.new(1, 0) }, sliderKnob)
addStroke(sliderKnob, UI.ACCENT, 2)

local isDraggingSlider = false

local function setSmoothPercent(pct)
	local clamped = math.clamp(math.floor(pct + 0.5), 10, 85)
	state.aimSmoothPct = clamped
	local ratio = (clamped - 10) / (85 - 10)
	sliderFill.Size = UDim2.new(ratio, 0, 1, 0)
	sliderKnob.Position = UDim2.new(ratio, 0, 0.5, 0)

	local labelTag = "Suave"
	if clamped >= 65 then
		labelTag = "Firme"
	elseif clamped >= 38 then
		labelTag = "Medio"
	end
	sliderHeaderLbl.Text = string.format("🎚️ Fijación: %d%% (%s)", clamped, labelTag)
end

local function updateSliderFromX(posX)
	local absPos = sliderTrack.AbsolutePosition.X
	local absW = math.max(1, sliderTrack.AbsoluteSize.X)
	local ratio = math.clamp((posX - absPos) / absW, 0, 1)
	setSmoothPercent(10 + ratio * (85 - 10))
end

sliderTrack.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		isDraggingSlider = true
		updateSliderFromX(input.Position.X)
	end
end)

sliderKnob.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		isDraggingSlider = true
		updateSliderFromX(input.Position.X)
	end
end)

setSmoothPercent(state.aimSmoothPct)

local targetStatusLbl = makeLabel({
	Size = UDim2.new(1, -16, 0, 44),
	Position = UDim2.fromOffset(10, 174),
	Text = "Línea y cuadrito anclados al personaje",
	TextSize = 11,
	TextWrapped = true,
	TextColor3 = UI.TEXT_MUTED,
	ZIndex = 13,
}, aimCard)

--------------------------------------------------------------------
-- 3. INTERFAZ ROBAR HUEVO
--------------------------------------------------------------------
local panelEgg = create("Frame", {
	Name = "PanelRobarHuevo",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 12,
}, contentArea)

local eggTopCard = create("Frame", {
	Size = UDim2.new(1, 0, 0, 64),
	BackgroundColor3 = UI.CARD_BG,
	ZIndex = 12,
}, panelEgg)
create("UICorner", { CornerRadius = UDim.new(0, 10) }, eggTopCard)
addStroke(eggTopCard, UI.BTN_BG, 1)

local searchEggBtn = makeButton({
	Size = UDim2.new(0.34, -6, 0, 26),
	Position = UDim2.fromOffset(6, 5),
	Text = "🔍 Buscar huevo",
	TextSize = 11,
	BackgroundColor3 = UI.PANEL_BG,
	ZIndex = 13,
}, eggTopCard)
addStroke(searchEggBtn, UI.ACCENT, 1)

local saveLocBtn = makeButton({
	Size = UDim2.new(0.36, -6, 0, 26),
	Position = UDim2.new(0.34, 2, 0, 5),
	Text = "📍 Guardar ubicación",
	TextSize = 10,
	BackgroundColor3 = UI.PANEL_BG,
	ZIndex = 13,
}, eggTopCard)
addStroke(saveLocBtn, UI.BTN_BG, 1)

local autoReturnBtn = makeButton({
	Size = UDim2.new(0.30, -8, 0, 26),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -6, 0, 5),
	TextSize = 10,
	ZIndex = 13,
}, eggTopCard)

local tpEggActionBtn = makeButton({
	Size = UDim2.new(1, -12, 0, 24),
	Position = UDim2.fromOffset(6, 35),
	Text = "⚡ Teletransportarse",
	TextSize = 11,
	BackgroundColor3 = UI.ACCENT,
	TextColor3 = UI.PANEL_BG,
	ZIndex = 13,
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
	ZIndex = 12,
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

local function refreshAimUI()
	local isDuels = (state.aimMode == "Duels")
	local lineEntry = currentLineColorEntry()
	local boxEntry = currentBoxColorEntry()

	aimToggle.Text = state.aimOn and "ON" or "OFF"
	aimToggle.BackgroundColor3 = state.aimOn and UI.ON_COLOR or UI.OFF_COLOR
	aimPill.Text = state.aimOn and (isDuels and "DUELS+ALL" or "ALL ON") or "AIM OFF"
	aimPill.BackgroundColor3 = state.aimOn and (isDuels and UI.DUELS_C or UI.ON_COLOR) or UI.OFF_COLOR

	modeAllBtn.BackgroundColor3 = (not isDuels) and UI.ACCENT or UI.BTN_BG
	modeAllBtn.TextColor3 = (not isDuels) and UI.PANEL_BG or UI.TEXT_MAIN

	modeDuelsBtn.BackgroundColor3 = isDuels and UI.DUELS_C or UI.BTN_BG
	modeDuelsBtn.TextColor3 = isDuels and UI.PANEL_BG or UI.TEXT_MAIN

	partBtn.Text = state.aimPart == "Cuerpo" and "🛡️ Zona: Cuerpo" or "🎯 Zona: Cabeza"
	partBtn.BackgroundColor3 = state.aimPart == "Cuerpo" and UI.ACCENT or UI.BTN_BG
	partBtn.TextColor3 = state.aimPart == "Cuerpo" and UI.PANEL_BG or UI.TEXT_MAIN

	antennaBtn.Text = state.antennaOn and "📡 Antena: ON" or "📡 Antena: OFF"
	antennaBtn.BackgroundColor3 = state.antennaOn and UI.ON_COLOR or UI.BTN_BG

	lineColorBtn.Text = "📏 Línea: " .. lineEntry.name
	lineColorBtn.BackgroundColor3 = UI.PANEL_BG
	lineColorBtn.TextColor3 = lineEntry.color

	boxColorBtn.Text = "⬜ Cuadro: " .. boxEntry.name
	boxColorBtn.BackgroundColor3 = UI.PANEL_BG
	boxColorBtn.TextColor3 = boxEntry.color

	local modoTexto = isDuels and "Duels + Global" or "Todo Juego"
	targetStatusLbl.Text = string.format(
		"%s (%s) · Anclados al rival · Línea: %s · Cuadro: %s",
		modoTexto,
		state.aimPart,
		lineEntry.name,
		boxEntry.name
	)
end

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

lineColorBtn.Activated:Connect(function()
	state.lineColorIdx = (state.lineColorIdx % #LINE_PALETTE) + 1
	refreshAimUI()
end)

boxColorBtn.Activated:Connect(function()
	state.boxColorIdx = (state.boxColorIdx % #BOX_PALETTE) + 1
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
	teleportCFrame(CFrame.lookAt(pos, Vector3.new(cf.Position.X, cf.Y, cf.Position.Z)))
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
			ZIndex = 13,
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
			ZIndex = 13,
		}, eggList)
		addStroke(item, itemData.color, 1.3)
		makeLabel({
			Size = UDim2.new(1, -98, 0, 19),
			Position = UDim2.fromOffset(8, 3),
			Text = itemData.title,
			Font = Enum.Font.GothamBold,
			TextColor3 = itemData.color,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 14,
		}, item)
		makeLabel({
			Size = UDim2.new(1, -98, 0, 15),
			Position = UDim2.fromOffset(8, 22),
			Text = itemData.sub,
			TextSize = 11,
			TextColor3 = UI.TEXT_MUTED,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 14,
		}, item)

		local tpBtn = makeButton({
			Size = UDim2.fromOffset(84, 26),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -7, 0.5, 0),
			Text = "⚡ Teletransp.",
			TextSize = 10,
			BackgroundColor3 = UI.ACCENT,
			TextColor3 = UI.PANEL_BG,
			ZIndex = 14,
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
-- Detección de rivales (Duels + Respaldo Global Todo Juego)
--------------------------------------------------------------------
local TEAM_ATTR_KEYS = { "Team", "TeamId", "TeamName", "TeamColor", "Color", "Squad", "Group", "Side", "Faction" }

local function colorKey(c3)
	if typeof(c3) ~= "Color3" then return nil end
	return string.format("%d_%d_%d",
		math.floor(c3.R * 255 + 0.5),
		math.floor(c3.G * 255 + 0.5),
		math.floor(c3.B * 255 + 0.5)
	)
end

local function collectColorKeys(inst)
	local keys = {}
	if not inst then return keys end

	if inst:IsA("Player") then
		if inst.Team then keys["team:" .. inst.Team.Name] = true end
		if inst.TeamColor then keys["brick:" .. inst.TeamColor.Name] = true end
	end

	for _, k in ipairs(TEAM_ATTR_KEYS) do
		local v = inst:GetAttribute(k)
		if v ~= nil then
			if typeof(v) == "Color3" then
				keys["c3:" .. colorKey(v)] = true
			elseif typeof(v) == "BrickColor" then
				keys["brick:" .. v.Name] = true
			elseif tostring(v) ~= "" then
				keys["attr:" .. string.lower(tostring(v))] = true
			end
		end
	end

	if inst:IsA("Model") then
		local torso = inst:FindFirstChild("UpperTorso") or inst:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			keys["partc3:" .. colorKey(torso.Color)] = true
			keys["partbc:" .. torso.BrickColor.Name] = true
		end
		local hl = inst:FindFirstChildOfClass("Highlight")
		if hl and hl.FillColor then
			keys["hl:" .. colorKey(hl.FillColor)] = true
		end
	end

	return keys
end

local function sharesColorOrTeam(a, b)
	for k, _ in pairs(a) do
		if b[k] then return true end
	end
	return false
end

local function isSameTeamOrColor(otherPlayer, otherModel)
	if otherPlayer == player or otherModel == player.Character then return true end

	if otherPlayer and player.Team and otherPlayer.Team and player.Team == otherPlayer.Team then
		return true
	end
	if otherPlayer and player.TeamColor and otherPlayer.TeamColor and player.TeamColor == otherPlayer.TeamColor then
		return true
	end

	local myKeys = collectColorKeys(player)
	if player.Character then
		for k, _ in pairs(collectColorKeys(player.Character)) do myKeys[k] = true end
	end

	local otherKeys = {}
	if otherPlayer then
		for k, _ in pairs(collectColorKeys(otherPlayer)) do otherKeys[k] = true end
	end
	if otherModel then
		for k, _ in pairs(collectColorKeys(otherModel)) do otherKeys[k] = true end
	end

	return sharesColorOrTeam(myKeys, otherKeys)
end

local function cleanTargetName(rawName, isPlayer)
	if typeof(rawName) == "string" and rawName ~= "" then
		return rawName
	end
	return isPlayer and "Rival" or "Objetivo"
end

-- Ancla directa al pivote/cuerpo del personaje para que siga cualquier salto o desplazamiento rápido
local function getAnchoredBodyPoint(model)
	if not model then return nil, nil end

	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or root
	local head = model:FindFirstChild("Head")

	local anchorPart = root or torso or head or model:FindFirstChildWhichIsA("BasePart")
	if not anchorPart then return nil, nil end

	local pivotOk, pivotCf = pcall(function() return model:GetPivot() end)
	local basePos = (pivotOk and pivotCf and pivotCf.Position) or anchorPart.Position

	local aimPos
	if state.aimPart == "Cuerpo" then
		aimPos = (torso and torso:IsA("BasePart") and torso.Position) or basePos
	else
		aimPos = (head and head:IsA("BasePart") and head.Position) or (basePos + Vector3.new(0, 1.35, 0))
	end

	return anchorPart, basePos, aimPos
end

local function isModelAlive(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		return hum.Health > 0
	end
	return true
end

local function isTargetVisible(originPos, targetPos, targetModel)
	if not targetModel then return true end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	if player.Character then table.insert(ignore, player.Character) end
	params.FilterDescendantsInstances = ignore

	local dir = targetPos - originPos
	if dir.Magnitude < 0.2 then return true end

	local hit = workspace:Raycast(originPos, dir, params)
	if not hit or not hit.Instance then
		return true
	end
	return hit.Instance:IsDescendantOf(targetModel)
end

local function rivalCandidates(originPos, maxDist, mode)
	local filtered, fallbackAll, seenModels = {}, {}, {}
	local isDuels = (mode == "Duels")

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local c = p.Character
			if c and c ~= player.Character and isModelAlive(c) then
				local anchorPart, basePos, aimPos = getAnchoredBodyPoint(c)
				if anchorPart and basePos and aimPos then
					local d = (basePos - originPos).Magnitude
					if d <= maxDist then
						seenModels[c] = true
						local entry = {
							model = c,
							root = anchorPart,
							anchorPos = basePos,
							aimPart = anchorPart,
							aimPos = aimPos,
							name = cleanTargetName(p.DisplayName ~= "" and p.DisplayName or p.Name, true),
							player = p,
							dist = d,
						}
						table.insert(fallbackAll, entry)
						if not isDuels or (not isSameTeamOrColor(p, c)) then
							table.insert(filtered, entry)
						end
					end
				end
			end
		end
	end

	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("Humanoid") and desc.Health > 0 then
			local m = desc.Parent
			if m and m:IsA("Model") and not seenModels[m] and m ~= player.Character then
				local anchorPart, basePos, aimPos = getAnchoredBodyPoint(m)
				if anchorPart and basePos and aimPos then
					local d = (basePos - originPos).Magnitude
					if d <= maxDist then
						seenModels[m] = true
						local entry = {
							model = m,
							root = anchorPart,
							anchorPos = basePos,
							aimPart = anchorPart,
							aimPos = aimPos,
							name = cleanTargetName(m.Name, false),
							player = nil,
							dist = d,
						}
						table.insert(fallbackAll, entry)
						if not isDuels or (not isSameTeamOrColor(nil, m)) then
							table.insert(filtered, entry)
						end
					end
				end
			end
		end
	end

	local result = (#filtered > 0) and filtered or fallbackAll
	table.sort(result, function(a, b)
		return a.dist < b.dist
	end)
	return result
end

--------------------------------------------------------------------
-- Línea y cuadrito 100 % anclados al personaje + punto + metros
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

	local box = create("Frame", {
		Name = "EnemyBox",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.BOX_COLOR,
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
	}, antennaLayer)
	create("UICorner", { CornerRadius = UDim.new(0, 4) }, box)
	local boxStroke = create("UIStroke", {
		Color = UI.BOX_COLOR,
		Thickness = 1.6,
		Transparency = 0.05,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, box)

	local line = create("Frame", {
		Name = "TracerLine",
		Size = UDim2.fromOffset(2, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.ANTENNA_C,
		BorderSizePixel = 0,
		BackgroundTransparency = 0.15,
		Visible = false,
		ZIndex = 2,
	}, antennaLayer)

	local dot = create("Frame", {
		Name = "AimDot",
		Size = UDim2.fromOffset(7, 7),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.FIRE_RED,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 4,
	}, antennaLayer)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)

	local tag = makeLabel({
		Name = "DistTag",
		Size = UDim2.fromOffset(160, 14),
		AnchorPoint = Vector2.new(0.5, 1),
		TextSize = 10,
		Font = Enum.Font.GothamBold,
		TextColor3 = UI.BOX_COLOR,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.25,
		Visible = false,
		ZIndex = 5,
	}, antennaLayer)

	entry = { box = box, boxStroke = boxStroke, line = line, dot = dot, tag = tag }
	tracerPool[idx] = entry
	return entry
end

local function hideAllTracers()
	antennaLayer.Visible = false
	for _, entry in ipairs(tracerPool) do
		entry.box.Visible = false
		entry.line.Visible = false
		entry.dot.Visible = false
		entry.tag.Visible = false
	end
end

local function updateAntennas(cam, rivalList)
	if not state.antennaOn or not cam then
		hideAllTracers()
		return
	end
	antennaLayer.Visible = true
	local screenSize = cam.ViewportSize
	local origin2D = Vector2.new(screenSize.X * 0.5, screenSize.Y * 0.88)
	local maxCount = math.max(#tracerPool, #rivalList)
	local modeTag = (state.aimMode == "Duels") and "[Duel] " or "[All] "
	local lineCol = currentLineColorEntry().color
	local boxCol = currentBoxColorEntry().color

	for i = 1, maxCount do
		local entry = getTracer(i)
		local obj = rivalList[i]
		if not obj then
			entry.box.Visible = false
			entry.line.Visible = false
			entry.dot.Visible = false
			entry.tag.Visible = false
		else
			local anchorWorld = obj.anchorPos or (obj.root and obj.root.Position) or obj.aimPos
			local anchorScr, anchorOnScreen = cam:WorldToViewportPoint(anchorWorld)

			if not anchorOnScreen or anchorScr.Z <= 0.1 then
				entry.box.Visible = false
				entry.line.Visible = false
				entry.dot.Visible = false
				entry.tag.Visible = false
			else
				local anchored2D = Vector2.new(anchorScr.X, anchorScr.Y)
				local boxH = math.clamp(2200 / math.max(6, anchorScr.Z), 22, 160)
				local boxW = boxH * 0.65

				entry.box.Visible = true
				entry.box.Size = UDim2.fromOffset(boxW, boxH)
				entry.box.Position = UDim2.fromOffset(anchored2D.X, anchored2D.Y)
				entry.box.BackgroundColor3 = boxCol
				entry.boxStroke.Color = boxCol

				entry.dot.Visible = true
				entry.dot.Position = UDim2.fromOffset(anchored2D.X, anchored2D.Y)
				entry.dot.BackgroundColor3 = UI.FIRE_RED
				entry.dot.Size = UDim2.fromOffset(7, 7)

				local delta = anchored2D - origin2D
				local distPx = delta.Magnitude

				if distPx < 4 then
					entry.line.Visible = false
				else
					entry.line.Visible = true
					entry.line.BackgroundColor3 = lineCol
					entry.line.Size = UDim2.fromOffset(distPx, 2)
					entry.line.Position = UDim2.fromOffset((origin2D.X + anchored2D.X) * 0.5, (origin2D.Y + anchored2D.Y) * 0.5)
					entry.line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
				end

				local topEdgeY = anchored2D.Y - (boxH * 0.5) - 3
				entry.tag.Visible = true
				entry.tag.TextColor3 = boxCol
				entry.tag.Position = UDim2.fromOffset(anchored2D.X, math.max(16, topEdgeY))
				entry.tag.Text = modeTag .. obj.name .. " " .. math.floor(obj.dist) .. "m"
			end
		end
	end
end

--------------------------------------------------------------------
-- Circulito al ver cuerpo + Despegue al mover la pantalla
--------------------------------------------------------------------
local panCooldownUntil = 0
local lastTouchPos = {}
local bubble

local function isPointInsideGui(pos2D, guiObj)
	if not guiObj or not guiObj.Visible then return false end
	local topLeft = guiObj.AbsolutePosition
	local size = guiObj.AbsoluteSize
	return pos2D.X >= topLeft.X and pos2D.X <= (topLeft.X + size.X)
		and pos2D.Y >= topLeft.Y and pos2D.Y <= (topLeft.Y + size.Y)
end

local function isTouchOnMenu(pos2D)
	return isPointInsideGui(pos2D, main) or isPointInsideGui(pos2D, bubble)
end

local function isJoystickTouch(pos2D)
	local scr = gui.AbsoluteSize
	return pos2D.X <= (scr.X * 0.35) and pos2D.Y >= (scr.Y * 0.45)
end

local function notifyPanMovement(delta2D)
	if delta2D.Magnitude >= CFG.PAN_DRAG_THRESHOLD then
		panCooldownUntil = os.clock() + CFG.PAN_COOLDOWN_SECONDS
	end
end

local function findVisibleRivalInCircle(cam, rivalList)
	if not cam or #rivalList == 0 then return nil end
	local viewport = cam.ViewportSize
	local center = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
	local camPos = cam.CFrame.Position
	local best = nil
	local bestDistPx = CFG.AIM_CAPTURE_RADIUS_PX

	for _, r in ipairs(rivalList) do
		local visibleOk = (not CFG.REQUIRE_VISIBLE_FOR_AIM) or isTargetVisible(camPos, r.aimPos, r.model)
		if visibleOk then
			local scr, onScreen = cam:WorldToViewportPoint(r.aimPos)
			if onScreen and scr.Z > 0 then
				local pxDist = (Vector2.new(scr.X, scr.Y) - center).Magnitude
				if pxDist <= bestDistPx then
					bestDistPx = pxDist
					best = r
				end
			end
		end
	end

	return best
end

local function currentStickAlpha()
	local ratio = math.clamp((state.aimSmoothPct - 10) / (85 - 10), 0, 1)
	return CFG.AIM_SMOOTH_MIN + ratio * (CFG.AIM_SMOOTH_MAX - CFG.AIM_SMOOTH_MIN)
end

local function applyAimToCamera(cam)
	if not state.unlocked or state.expired then return end
	if not state.aimOn or not cam then return end
	if os.clock() < panCooldownUntil then return end

	local originPos = cam.CFrame.Position
	local aimLimit = (state.aimMode == "Duels") and CFG.AIM_MAX_DISTANCE_DUELS or CFG.AIM_MAX_DISTANCE_ALL
	local candidates = rivalCandidates(originPos, aimLimit, state.aimMode)
	local target = findVisibleRivalInCircle(cam, candidates)
	if not target or not target.aimPos then return end

	local toTarget = target.aimPos - originPos
	if toTarget.Magnitude < 0.05 then return end

	local currentLook = cam.CFrame.LookVector
	local desiredLook = toTarget.Unit
	local blendedLook = currentLook:Lerp(desiredLook, currentStickAlpha())
	if blendedLook.Magnitude > 0.001 then
		local finalLook = blendedLook.Unit
		local rightVec = finalLook:Cross(Vector3.yAxis)
		if rightVec.Magnitude < 0.001 then
			rightVec = Vector3.xAxis
		else
			rightVec = rightVec.Unit
		end
		local upVec = rightVec:Cross(finalLook).Unit
		cam.CFrame = CFrame.fromMatrix(originPos, rightVec, upVec, -finalLook)
	end
end

--------------------------------------------------------------------
-- Burbuja, minimizar al instante y arrastre táctil fluido
--------------------------------------------------------------------
bubble = makeButton({
	Name = "Burbuja",
	Size = UDim2.fromOffset(62, 62),
	Position = UDim2.fromOffset(24, 90),
	BackgroundColor3 = UI.PANEL_BG,
	Text = "⚡",
	TextSize = 26,
	TextColor3 = UI.ACCENT,
	AutoButtonColor = true,
	Visible = false,
	ZIndex = 40,
}, gui)
create("UICorner", { CornerRadius = UDim.new(1, 0) }, bubble)
addStroke(bubble, UI.ACCENT, 2)

local draggingMenu = false
local draggingBubble = false
local dragStartPos = nil
local dragFrameOffset = nil
local didDrag = false

local function getPos2D(input)
	return Vector2.new(input.Position.X, input.Position.Y)
end

local function minimizeMenu()
	if not state.unlocked or state.expired then return end
	draggingMenu = false
	draggingBubble = false
	dragStartPos = nil
	dragFrameOffset = nil
	didDrag = false
	local bx, by = clampFramePos(bubble, main.AbsolutePosition.X, main.AbsolutePosition.Y)
	bubble.Position = UDim2.fromOffset(bx, by)
	main.Visible = false
	bubble.Visible = true
end

local function restoreFromBubble()
	if not state.unlocked or state.expired then return end
	draggingMenu = false
	draggingBubble = false
	dragStartPos = nil
	dragFrameOffset = nil
	didDrag = false
	local mx, my = clampFramePos(main, bubble.AbsolutePosition.X, bubble.AbsolutePosition.Y)
	main.Position = UDim2.fromOffset(mx, my)
	bubble.Visible = false
	main.Visible = true
end

local function lockExpired()
	state.unlocked = false
	state.expired = true
	state.aimOn = false
	state.antennaOn = false
	state.speedOn = false
	state.jumpOn = false
	refreshAimUI()
	hideAllTracers()
	main.Visible = false
	bubble.Visible = false
	passCard.Visible = true
	passBox.Text = ""
	passBox.TextEditable = false
	passMsgLbl.TextColor3 = UI.FIRE_RED
	passMsgLbl.Text = "⛔ Pasaron 24h desde tu 1ra activación."
	passBtn.Text = "🔒 Bloqueado"
	passBtn.BackgroundColor3 = UI.OFF_COLOR
	passBtn.TextColor3 = UI.TEXT_MAIN
end

local function updateTimerDisplay()
	local exp = getExpiresAt()
	if not exp then
		passTimerPill.Text = "⏳ 24h 00m 00s"
		return
	end
	local rem = math.max(0, exp - nowUnix())
	passTimerPill.Text = "⏳ " .. formatRemaining(rem)
	if rem <= 3600 then
		passTimerPill.TextColor3 = UI.DUELS_C
	else
		passTimerPill.TextColor3 = UI.ON_COLOR
	end
	passTimerPill.BackgroundColor3 = UI.BTN_BG
end

local function openMenu()
	if not state.firstActivatedAt then
		state.firstActivatedAt = nowUnix()
		saveActivationTime(state.firstActivatedAt)
	end
	state.unlocked = true
	state.expired = false
	passCard.Visible = false
	bubble.Visible = false
	main.Visible = true
	updateTimerDisplay()
end

local function checkPassword()
	if isExpiredNow() then
		lockExpired()
		return
	end

	local typed = string.gsub(passBox.Text or "", "^%s*(.-)%s*$", "%1")
	if typed ~= CFG.PASSWORD then
		passMsgLbl.TextColor3 = UI.FIRE_RED
		passMsgLbl.Text = "Contraseña incorrecta."
		return
	end

	passMsgLbl.Text = ""
	openMenu()
end

passBtn.Activated:Connect(checkPassword)
passBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		checkPassword()
	end
end)

if state.firstActivatedAt then
	if isExpiredNow() then
		lockExpired()
	else
		openMenu()
	end
end

task.spawn(function()
	while true do
		task.wait(0.5)
		if state.firstActivatedAt then
			if isExpiredNow() then
				if not state.expired then
					lockExpired()
				end
			elseif state.unlocked then
				updateTimerDisplay()
			end
		end
	end
end)

header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		local pt = getPos2D(input)
		if isPointInsideGui(pt, minBtn) then return end
		draggingMenu = true
		draggingBubble = false
		dragStartPos = pt
		dragFrameOffset = main.AbsolutePosition - pt
		didDrag = false
	end
end)

bubble.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		local pt = getPos2D(input)
		draggingBubble = true
		draggingMenu = false
		dragStartPos = pt
		dragFrameOffset = bubble.AbsolutePosition - pt
		didDrag = false
	end
end)

minBtn.MouseButton1Click:Connect(function()
	if not didDrag then minimizeMenu() end
end)
minBtn.Activated:Connect(function()
	if not didDrag then minimizeMenu() end
end)

bubble.MouseButton1Click:Connect(function()
	if not didDrag then restoreFromBubble() end
end)
bubble.Activated:Connect(function()
	if not didDrag then restoreFromBubble() end
end)

UIS.InputChanged:Connect(function(input)
	local pos2D = getPos2D(input)

	if isDraggingSlider and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
		updateSliderFromX(pos2D.X)
		return
	end

	if draggingMenu and main.Visible and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
		if dragStartPos and (pos2D - dragStartPos).Magnitude > 16 then
			didDrag = true
		end
		if dragFrameOffset then
			local nx, ny = clampFramePos(main, pos2D.X + dragFrameOffset.X, pos2D.Y + dragFrameOffset.Y)
			main.Position = UDim2.fromOffset(nx, ny)
		end
		return
	end

	if draggingBubble and bubble.Visible and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
		if dragStartPos and (pos2D - dragStartPos).Magnitude > 16 then
			didDrag = true
		end
		if dragFrameOffset then
			local nx, ny = clampFramePos(bubble, pos2D.X + dragFrameOffset.X, pos2D.Y + dragFrameOffset.Y)
			bubble.Position = UDim2.fromOffset(nx, ny)
		end
		return
	end

	if input.UserInputType == Enum.UserInputType.Touch then
		local prev = lastTouchPos[input]
		if prev then
			local stepDelta = pos2D - prev
			lastTouchPos[input] = pos2D
			if not isJoystickTouch(pos2D) then
				notifyPanMovement(stepDelta)
			end
		end
	elseif input.UserInputType == Enum.UserInputType.MouseMovement then
		notifyPanMovement(Vector2.new(input.Delta.X, input.Delta.Y))
	end
end)

UIS.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		local pos2D = getPos2D(input)
		if isTouchOnMenu(pos2D) then return end
		lastTouchPos[input] = pos2D
	end
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		draggingMenu = false
		draggingBubble = false
		dragStartPos = nil
		dragFrameOffset = nil
		isDraggingSlider = false
		task.defer(function()
			didDrag = false
		end)
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		lastTouchPos[input] = nil
	end
end)

local function updateRenderLoop()
	if not state.unlocked or state.expired then
		hideAllTracers()
		return
	end

	local root = rootPart()
	local cam = workspace.CurrentCamera
	if not root or not cam then
		hideAllTracers()
		return
	end

	local originPos = cam.CFrame.Position
	local maxDist = math.max(
		CFG.ANTENNA_MAX_DISTANCE,
		(state.aimMode == "Duels") and CFG.AIM_MAX_DISTANCE_DUELS or CFG.AIM_MAX_DISTANCE_ALL
	)
	local candidates = rivalCandidates(originPos, maxDist, state.aimMode)

	if state.antennaOn then
		local tracerList = {}
		for _, c in ipairs(candidates) do
			if c.dist <= CFG.ANTENNA_MAX_DISTANCE then
				table.insert(tracerList, c)
			end
		end
		updateAntennas(cam, tracerList)
	else
		hideAllTracers()
	end

	if state.aimOn then
		applyAimToCamera(cam)
	end
end

local function updateHeartbeatLoop()
	if not state.unlocked or state.expired then return end
	if not state.aimOn then return end
	local cam = workspace.CurrentCamera
	if cam then
		applyAimToCamera(cam)
	end
end

pcall(function() RunService:UnbindFromRenderStep(CFG.BIND_RENDER) end)
RunService:BindToRenderStep(CFG.BIND_RENDER, Enum.RenderPriority.Last.Value, updateRenderLoop)

pcall(function() RunService:UnbindFromHeartbeat(CFG.BIND_HEARTBEAT) end)
RunService:BindToHeartbeat(CFG.BIND_HEARTBEAT, updateHeartbeatLoop)
