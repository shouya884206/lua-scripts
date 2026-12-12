-- MenuHabilidades (LocalScript) — VERSIÓN DE PRUEBA, aparte del juego
-- Ponlo en: StarterPlayer > StarterPlayerScripts
-- Solo aparece para el dueño del juego.
--
-- Funciones:
--   * Velocidad y salto personalizados
--   * Mirilla con auto apuntado (con un arma en la mano) a jugadores y jefes
--   * Lista de huevos del mapa (clase, tamaño, hábitat) para teletransportarse
--   * Botón "–" que lo minimiza a un circulito flotante que se arrastra

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
if game.CreatorType == Enum.CreatorType.User and player.UserId ~= game.CreatorId then
	return -- solo el dueño
end
local playerGui = player:WaitForChild("PlayerGui")

-- Config del juego (nombres de clases y alcance de armas), si existe
local Config
pcall(function()
	Config = require(ReplicatedStorage:WaitForChild("Shared", 5):WaitForChild("Config", 5))
end)

--------------------------------------------------------------------
-- Configuración
--------------------------------------------------------------------
local DEFAULT_SPEED = 16
local DEFAULT_JUMP = 50
local AIM_MAX_DISTANCE = 80 -- hasta dónde busca objetivos la mirilla

local ACCENT    = Color3.fromRGB(0, 200, 255)
local BG        = Color3.fromRGB(22, 22, 32)
local ROW_BG    = Color3.fromRGB(32, 32, 46)
local BTN_BG    = Color3.fromRGB(45, 45, 62)
local ON_COLOR  = Color3.fromRGB(0, 190, 110)
local OFF_COLOR = Color3.fromRGB(150, 50, 60)
local LOCK_RED  = Color3.fromRGB(255, 60, 60)
local WHITE     = Color3.new(1, 1, 1)

local state = {
	speedOn = false, speed = 32,
	jumpOn  = false, jump  = 100,
	aimOn   = false,
}

--------------------------------------------------------------------
-- Personaje
--------------------------------------------------------------------
local humanoid
local conns = {}

local function rootPart()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function apply()
	if not humanoid or not humanoid.Parent then return end
	humanoid.WalkSpeed = state.speedOn and state.speed or DEFAULT_SPEED
	humanoid.UseJumpPower = true
	humanoid.JumpPower = state.jumpOn and state.jump or DEFAULT_JUMP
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
		TextSize = 15,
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
local gui = make("ScreenGui", {
	Name = "MenuHabilidades",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 999999,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

--------------------------------------------------------------------
-- Menú principal
--------------------------------------------------------------------
local MAIN_W, MAIN_H = 260, 318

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

-- Único botón de la barra: minimizar
local minBtn = button({
	Size = UDim2.fromOffset(32, 32),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Text = "–",
	TextSize = 22,
}, titleBar)

-- Dos vistas dentro del menú: habilidades y lista de huevos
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
		Size = UDim2.new(1, -20, 0, 74),
		Position = UDim2.fromOffset(10, y),
		BackgroundColor3 = ROW_BG,
	}, viewMain)
	corner(row)

	label({ Size = UDim2.new(1, -90, 0, 30), Position = UDim2.fromOffset(10, 4), Text = labelText }, row)

	local toggle = button({
		Size = UDim2.fromOffset(64, 26),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		TextSize = 14,
	}, row)

	local minus = button({ Size = UDim2.fromOffset(40, 30), Position = UDim2.fromOffset(10, 38), Text = "−", TextSize = 20 }, row)

	local box = make("TextBox", {
		Size = UDim2.new(1, -120, 0, 30),
		Position = UDim2.fromOffset(56, 38),
		BackgroundColor3 = BTN_BG,
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = ACCENT,
	}, row)
	corner(box, UDim.new(0, 8))

	local plus = button({
		Size = UDim2.fromOffset(40, 30),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 38),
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

makeValueRow(6,  "🏃 Velocidad", "speed", "speedOn", 4,  0, 500)
makeValueRow(88, "🦘 Salto",     "jump",  "jumpOn",  10, 0, 500)

-- Fila: mirilla
local aimRow = make("Frame", {
	Size = UDim2.new(1, -20, 0, 40),
	Position = UDim2.fromOffset(10, 170),
	BackgroundColor3 = ROW_BG,
}, viewMain)
corner(aimRow)
label({ Size = UDim2.new(1, -90, 1, 0), Position = UDim2.fromOffset(10, 0), Text = "🎯 Mirilla" }, aimRow)
local aimToggle = button({
	Size = UDim2.fromOffset(64, 26),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	TextSize = 14,
}, aimRow)
local function refreshAim()
	aimToggle.Text = state.aimOn and "ON" or "OFF"
	aimToggle.BackgroundColor3 = state.aimOn and ON_COLOR or OFF_COLOR
end
aimToggle.Activated:Connect(function()
	state.aimOn = not state.aimOn
	refreshAim()
end)
refreshAim()

-- Fila: abrir lista de huevos
local eggsBtn = button({
	Size = UDim2.new(1, -20, 0, 40),
	Position = UDim2.fromOffset(10, 218),
	Text = "🥚 Teletransporte a huevos",
	BackgroundColor3 = ROW_BG,
}, viewMain)
stroke(eggsBtn, ACCENT, 1)

--------------------------------------------------------------------
-- Vista: lista de huevos
--------------------------------------------------------------------
local backBtn = button({ Size = UDim2.fromOffset(90, 30), Position = UDim2.fromOffset(10, 4), Text = "← Volver", TextSize = 14 }, viewEggs)
local reloadBtn = button({
	Size = UDim2.fromOffset(90, 30),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 4),
	Text = "↻ Buscar",
	TextSize = 14,
}, viewEggs)

local list = make("ScrollingFrame", {
	Size = UDim2.new(1, -20, 1, -48),
	Position = UDim2.fromOffset(10, 40),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = ACCENT,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, viewEggs)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local function rarityInfo(part)
	local idx = part:GetAttribute("Rarity")
	local r = Config and Config.Rarities and idx and Config.Rarities[idx]
	if r then return r.name, r.color, idx end
	return part.Name, WHITE, idx or 0
end

-- Tamaño y mutación, leídos del cartel del huevo
local function eggSubtitle(part)
	local info = part:FindFirstChild("Info")
	if not info then return nil end
	local texts = {}
	for _, d in ipairs(info:GetDescendants()) do
		if d:IsA("TextLabel") then table.insert(texts, d.Text) end
	end
	return texts[2]
end

local function teleportTo(part)
	local root = rootPart()
	if not root or not part.Parent then return end
	local side = part.Size.X / 2 + 4
	local pos = part.Position + Vector3.new(side, -part.Size.Y / 2 + 3, 0)
	root.CFrame = CFrame.lookAt(pos, Vector3.new(part.Position.X, pos.Y, part.Position.Z))
	root.AssemblyLinearVelocity = Vector3.zero
end

local function fillEggs()
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local folder = workspace:FindFirstChild("Eggs")
	local eggs = {}
	if folder then
		for _, p in ipairs(folder:GetChildren()) do
			if p:IsA("BasePart") then table.insert(eggs, p) end
		end
	end
	-- Los de mejor clase primero
	table.sort(eggs, function(a, b)
		return (a:GetAttribute("Rarity") or 0) > (b:GetAttribute("Rarity") or 0)
	end)

	if #eggs == 0 then
		label({ Size = UDim2.new(1, 0, 0, 40), Text = "No hay huevos en el mapa.", TextXAlignment = Enum.TextXAlignment.Center }, list)
		return
	end

	for i, egg in ipairs(eggs) do
		local name, color = rarityInfo(egg)
		local habitat = egg:GetAttribute("Habitat")
		local sub = eggSubtitle(egg) or (egg.Name == "HuevoSuelto" and "Huevo suelto" or "")
		local item = button({
			Size = UDim2.new(1, -6, 0, 46),
			BackgroundColor3 = ROW_BG,
			Text = "",
			LayoutOrder = i,
		}, list)
		stroke(item, color, 1.5)
		label({
			Size = UDim2.new(1, -16, 0, 22),
			Position = UDim2.fromOffset(8, 3),
			Text = "Huevo " .. name,
			Font = Enum.Font.GothamBold,
			TextColor3 = color,
		}, item)
		label({
			Size = UDim2.new(1, -16, 0, 18),
			Position = UDim2.fromOffset(8, 24),
			Text = sub .. (habitat and ("  ·  Hábitat " .. habitat) or ""),
			TextSize = 12,
			TextColor3 = Color3.fromRGB(190, 190, 210),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, item)
		item.Activated:Connect(function() teleportTo(egg) end)
	end
end

eggsBtn.Activated:Connect(function()
	viewMain.Visible = false
	viewEggs.Visible = true
	fillEggs()
end)
backBtn.Activated:Connect(function()
	viewEggs.Visible = false
	viewMain.Visible = true
end)
reloadBtn.Activated:Connect(fillEggs)

--------------------------------------------------------------------
-- Mirilla con auto apuntado
--------------------------------------------------------------------
local reticle = make("Frame", {
	Size = UDim2.fromOffset(46, 46),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1,
	Visible = false,
}, gui)
corner(reticle, UDim.new(1, 0))
local reticleStroke = stroke(reticle, LOCK_RED, 2.5)
local dot = make("Frame", {
	Size = UDim2.fromOffset(6, 6),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = LOCK_RED,
}, reticle)
corner(dot, UDim.new(1, 0))
local reticleText = label({
	Size = UDim2.fromOffset(160, 18),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 1, 4),
	TextSize = 12,
	Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextStrokeTransparency = 0.3,
}, reticle)

local function equippedWeapon()
	local c = player.Character
	if not c then return nil end
	for _, t in ipairs(c:GetChildren()) do
		if t:IsA("Tool") and t:GetAttribute("WeaponIndex") then return t end
	end
	return nil
end

local function weaponRange(tool)
	local i = tool:GetAttribute("WeaponIndex")
	local w = Config and Config.Weapons and Config.Weapons[i]
	return w and w.range or 10
end

-- Jugadores vivos y jefes (carpeta "Jefes")
local function candidates()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			local h = c and c:FindFirstChildOfClass("Humanoid")
			if r and h and h.Health > 0 then
				table.insert(out, { root = r, name = p.DisplayName })
			end
		end
	end
	local jefes = workspace:FindFirstChild("Jefes")
	if jefes then
		for _, m in ipairs(jefes:GetChildren()) do
			local r = m:FindFirstChild("HumanoidRootPart")
			if r then table.insert(out, { root = r, name = "Jefe" }) end
		end
	end
	return out
end

local autoRotateOff = false
local function releaseAim()
	reticle.Visible = false
	if autoRotateOff and humanoid then
		humanoid.AutoRotate = true
	end
	autoRotateOff = false
end

RunService.RenderStepped:Connect(function()
	local tool = state.aimOn and equippedWeapon()
	local root = rootPart()
	if not tool or not root or not humanoid then
		releaseAim()
		return
	end

	-- El más cercano
	local best, bestDist
	for _, c in ipairs(candidates()) do
		local d = (c.root.Position - root.Position).Magnitude
		if d <= AIM_MAX_DISTANCE and (not bestDist or d < bestDist) then
			best, bestDist = c, d
		end
	end
	if not best then
		releaseAim()
		return
	end

	-- El personaje mira al objetivo (las armas golpean hacia donde miras)
	if not autoRotateOff then
		humanoid.AutoRotate = false
		autoRotateOff = true
	end
	local tp = best.root.Position
	root.CFrame = CFrame.lookAt(root.Position, Vector3.new(tp.X, root.Position.Y, tp.Z))

	-- Mirilla sobre el objetivo: roja si está a tu alcance, blanca si no
	local cam = workspace.CurrentCamera
	local screen, onScreen = cam:WorldToViewportPoint(tp)
	reticle.Visible = onScreen
	if onScreen then
		reticle.Position = UDim2.fromOffset(screen.X, screen.Y)
		local inRange = bestDist <= weaponRange(tool)
		local col = inRange and LOCK_RED or WHITE
		reticleStroke.Color = col
		dot.BackgroundColor3 = col
		reticleText.TextColor3 = col
		reticleText.Text = best.name .. "  " .. math.floor(bestDist) .. " m"
	end
end)

--------------------------------------------------------------------
-- Circulito flotante y arrastre
--------------------------------------------------------------------
local bubble = make("TextButton", {
	Name = "Burbuja",
	Size = UDim2.fromOffset(60, 60),
	BackgroundColor3 = BG,
	Text = "⚡",
	TextSize = 28,
	Font = Enum.Font.GothamBold,
	TextColor3 = ACCENT,
	AutoButtonColor = false,
	Visible = false,
}, gui)
corner(bubble, UDim.new(1, 0))
stroke(bubble, ACCENT, 2)

local function clampPos(obj, x, y)
	local screen = gui.AbsoluteSize
	local w, h = obj.Size.X.Offset, obj.Size.Y.Offset
	return math.clamp(x, 0, math.max(0, screen.X - w)),
	       math.clamp(y, 0, math.max(0, screen.Y - h))
end

local function makeDraggable(handle, target, onTap)
	local dragging, moved = false, false
	local dragInput, startInput, startPos

	handle.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			dragging, moved = true, false
			dragInput = input
			startInput = input.Position
			startPos = target.AbsolutePosition
		end
	end)

	UIS.InputChanged:Connect(function(input)
		if not dragging then return end
		local isMouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if input ~= dragInput and not isMouse then return end
		local delta = input.Position - startInput
		if not moved and delta.Magnitude < 8 then return end
		moved = true
		local x, y = clampPos(target, startPos.X + delta.X, startPos.Y + delta.Y)
		target.Position = UDim2.fromOffset(x, y)
	end)

	UIS.InputEnded:Connect(function(input)
		if not dragging then return end
		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			if not moved and onTap then onTap() end
		end
	end)
end

makeDraggable(titleBar, main)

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
