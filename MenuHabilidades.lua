-- MenuHabilidades.lua
-- * Velocidad y Salto
-- * Aim con botón flotante "🎯 DISPARAR" (arrastrable + candado 🔒/🔓 para fijarlo y que no se mueva al disparar)
-- * Antena ON/OFF + Teletransporte a huevos con regreso a inicio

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
-- Configuración
--------------------------------------------------------------------
local DEFAULT_SPEED = 16
local DEFAULT_JUMP = 50
local AIM_MAX_DISTANCE = 220
local ANTENNA_MAX_DISTANCE = 115
local BIND_NAME = "MenuHabilidades_PreciseAim"

local ACCENT    = Color3.fromRGB(0, 200, 255)
local BG        = Color3.fromRGB(22, 22, 32)
local ROW_BG    = Color3.fromRGB(32, 32, 46)
local BTN_BG    = Color3.fromRGB(45, 45, 62)
local ON_COLOR  = Color3.fromRGB(0, 190, 110)
local OFF_COLOR = Color3.fromRGB(150, 50, 60)
local LOCK_RED  = Color3.fromRGB(255, 60, 60)
local ANTENNA_C = Color3.fromRGB(255, 190, 40)
local WHITE     = Color3.new(1, 1, 1)

local state = {
	speedOn = false, speed = 36,
	jumpOn  = false, jump  = 140,
	aimOn   = false,
	aimPart = "Cuerpo", -- "Cabeza" o "Cuerpo"
	antennaOn = false,
	strongLock = false,
	shootButtonLocked = true, -- Fijo por defecto para que no se corra al disparar
	homeCFrame = nil,
	returnOnEgg = true,
	watchingEgg = false,
}

--------------------------------------------------------------------
-- Personaje y punto de inicio
--------------------------------------------------------------------
local humanoid
local conns = {}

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

local function apply()
	local hum = currentHumanoid()
	if not hum then return end
	hum.WalkSpeed = state.speedOn and state.speed or DEFAULT_SPEED
	hum.UseJumpPower = true
	local targetJump = state.jumpOn and state.jump or DEFAULT_JUMP
	hum.JumpPower = targetJump
	pcall(function()
		hum.JumpHeight = state.jumpOn and math.clamp(state.jump * 0.15, 7.2, 120) or 7.2
	end)
end

local function hookHumanoid(hum)
	for _, c in ipairs(conns) do c:Disconnect() end
	table.clear(conns)
	humanoid = hum
	table.insert(conns, hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if state.speedOn and hum.WalkSpeed ~= state.speed then hum.WalkSpeed = state.speed end
	end))
	table.insert(conns, hum:GetPropertyChangedSignal("JumpPower"):Connect(function()
		if state.jumpOn and hum.JumpPower ~= state.jump then hum.JumpPower = state.jump end
	end))
	apply()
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
	if root then
		state.homeCFrame = root.CFrame
		return true
	end
	return false
end

local function returnToHome()
	if not state.homeCFrame then return false end
	teleportCFrame(state.homeCFrame)
	state.watchingEgg = false
	return true
end

--------------------------------------------------------------------
-- Helpers de UI
--------------------------------------------------------------------
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function corner(obj, r)
	make("UICorner", { CornerRadius = r or UDim.new(0, 10) }, obj)
end

local function stroke(obj, color, t)
	return make("UIStroke", {
		Color = color, Thickness = t or 1.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, obj)
end

local function button(props, parent)
	local b = make("TextButton", {
		BackgroundColor3 = BTN_BG,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = WHITE,
		AutoButtonColor = true,
	}, parent)
	for k, v in pairs(props) do b[k] = v end
	corner(b, UDim.new(0, 8))
	return b
end

local function label(props, parent)
	local l = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	for k, v in pairs(props) do l[k] = v end
	return l
end

--------------------------------------------------------------------
-- ScreenGui
--------------------------------------------------------------------
local oldGui = playerGui:FindFirstChild("MenuHabilidades")
if oldGui then oldGui:Destroy() end

local gui = make("ScreenGui", {
	Name = "MenuHabilidades",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 999999,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local MAIN_W, MAIN_H = 264, 404

local main = make("Frame", {
	Name = "Menu",
	Size = UDim2.fromOffset(MAIN_W, MAIN_H),
	Position = UDim2.fromOffset(40, 60),
	BackgroundColor3 = BG,
	Active = true,
}, gui)
corner(main, UDim.new(0, 14))
stroke(main, ACCENT, 2)

local titleBar = make("Frame", {
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Active = true,
}, main)

label({
	Size = UDim2.new(1, -56, 1, 0),
	Position = UDim2.fromOffset(14, 0),
	Text = "⚡ Habilidades",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
}, titleBar)

local minBtn = button({
	Size = UDim2.fromOffset(32, 32),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Text = "–",
	TextSize = 22,
}, titleBar)

local viewMain = make("Frame", {
	Size = UDim2.new(1, 0, 1, -40),
	Position = UDim2.fromOffset(0, 40),
	BackgroundTransparency = 1,
}, main)

local viewEggs = make("Frame", {
	Size = UDim2.new(1, 0, 1, -40),
	Position = UDim2.fromOffset(0, 40),
	BackgroundTransparency = 1,
	Visible = false,
}, main)

--------------------------------------------------------------------
-- Filas de velocidad / salto
--------------------------------------------------------------------
local function makeValueRow(y, labelText, valueKey, onKey, step, minV, maxV)
	local row = make("Frame", {
		Size = UDim2.new(1, -20, 0, 72),
		Position = UDim2.fromOffset(10, y),
		BackgroundColor3 = ROW_BG,
	}, viewMain)
	corner(row)

	label({ Size = UDim2.new(1, -90, 0, 28), Position = UDim2.fromOffset(10, 4), Text = labelText }, row)

	local toggle = button({
		Size = UDim2.fromOffset(64, 24),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		TextSize = 13,
	}, row)

	local minus = button({ Size = UDim2.fromOffset(40, 28), Position = UDim2.fromOffset(10, 36), Text = "−", TextSize = 20 }, row)

	local box = make("TextBox", {
		Size = UDim2.new(1, -120, 0, 28),
		Position = UDim2.fromOffset(56, 36),
		BackgroundColor3 = BTN_BG,
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = ACCENT,
	}, row)
	corner(box, UDim.new(0, 8))

	local plus = button({
		Size = UDim2.fromOffset(40, 28),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 36),
		Text = "+",
		TextSize = 20,
	}, row)

	local function refresh()
		box.Text = tostring(state[valueKey])
		toggle.Text = state[onKey] and "ON" or "OFF"
		toggle.BackgroundColor3 = state[onKey] and ON_COLOR or OFF_COLOR
	end
	local function setValue(v)
		state[valueKey] = math.clamp(math.floor(v + 0.5), minV, maxV)
		refresh()
		apply()
	end

	toggle.Activated:Connect(function()
		state[onKey] = not state[onKey]
		refresh()
		apply()
	end)
	minus.Activated:Connect(function() setValue(state[valueKey] - step) end)
	plus.Activated:Connect(function() setValue(state[valueKey] + step) end)
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then setValue(n) else refresh() end
	end)
	refresh()
end

makeValueRow(6,  "🏃 Velocidad", "speed", "speedOn", 6,  0, 500)
makeValueRow(84, "🦘 Salto",     "jump",  "jumpOn",  20, 0, 600)

-- Contenedor flotante del botón de disparo + candado para fijarlo/moverlo
local shootHolder = make("Frame", {
	Name = "ContenedorDisparoAim",
	Size = UDim2.fromOffset(92, 92),
	Position = UDim2.new(1, -120, 0.60, 0),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 10,
}, gui)

local shootBtn = make("TextButton", {
	Name = "BotonDisparoAim",
	Size = UDim2.fromOffset(76, 76),
	Position = UDim2.fromOffset(8, 12),
	BackgroundColor3 = LOCK_RED,
	Text = "🎯\nDISPARAR",
	TextSize = 12,
	Font = Enum.Font.GothamBold,
	TextColor3 = WHITE,
	AutoButtonColor = true,
	ZIndex = 10,
}, shootHolder)
corner(shootBtn, UDim.new(1, 0))
local shootStroke = stroke(shootBtn, WHITE, 2)

local pinBtn = make("TextButton", {
	Name = "CandadoDisparo",
	Size = UDim2.fromOffset(30, 30),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -2, 0, 0),
	BackgroundColor3 = BG,
	Text = "🔒",
	TextSize = 14,
	Font = Enum.Font.GothamBold,
	TextColor3 = WHITE,
	AutoButtonColor = true,
	ZIndex = 12,
}, shootHolder)
corner(pinBtn, UDim.new(1, 0))
stroke(pinBtn, ON_COLOR, 1.5)

-- Fila: Aim Cabeza / Cuerpo + antena + modo
local aimRow = make("Frame", {
	Size = UDim2.new(1, -20, 0, 126),
	Position = UDim2.fromOffset(10, 162),
	BackgroundColor3 = ROW_BG,
}, viewMain)
corner(aimRow)
label({ Size = UDim2.new(1, -90, 0, 24), Position = UDim2.fromOffset(10, 4), Text = "🎯 Aim + Botón Disparo" }, aimRow)

local aimToggle = button({
	Size = UDim2.fromOffset(64, 24),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 5),
	TextSize = 13,
}, aimRow)

local partBtn = button({
	Size = UDim2.new(0.5, -12, 0, 24),
	Position = UDim2.fromOffset(10, 30),
	TextSize = 11,
}, aimRow)

local antennaBtn = button({
	Size = UDim2.new(0.5, -12, 0, 24),
