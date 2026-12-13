-- MenuHabilidades.lua
-- * Velocidad y Salto
-- * Aim controlado a la cabeza de enemigos + Antenita ON/OFF
-- * Skin de cualquier usuario de Roblox (por nombre o UserId) + Observar jugador
-- * Teletransporte a huevos con regreso a inicio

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
local CROSSHAIR_LOCK_RADIUS = 42
local BIND_NAME = "MenuHabilidades_PreciseEnemyHeadAim"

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
	antennaOn = false,
	strongLock = true,
	autoFireOnTap = true,
	spectating = false,
	homeCFrame = nil,
	returnOnEgg = true,
	watchingEgg = false,
}

--------------------------------------------------------------------
-- Personaje y punto de inicio
--------------------------------------------------------------------
local humanoid
local conns = {}

local function rootPart()
	local c = player.Character
	return c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
end

local function apply()
	if not humanoid or not humanoid.Parent then return end
	humanoid.WalkSpeed = state.speedOn and state.speed or DEFAULT_SPEED
	humanoid.UseJumpPower = true
	local targetJump = state.jumpOn and state.jump or DEFAULT_JUMP
	humanoid.JumpPower = targetJump
	pcall(function()
		humanoid.JumpHeight = state.jumpOn and math.clamp(state.jump * 0.15, 7.2, 120) or 7.2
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

local MAIN_W, MAIN_H = 264, 452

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
		Size = UDim2.new(1, -20, 0, 70),
		Position = UDim2.fromOffset(10, y),
		BackgroundColor3 = ROW_BG,
	}, viewMain)
	corner(row)

	label({ Size = UDim2.new(1, -90, 0, 26), Position = UDim2.fromOffset(10, 4), Text = labelText }, row)

	local toggle = button({
		Size = UDim2.fromOffset(64, 24),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 5),
		TextSize = 13,
	}, row)

	local minus = button({ Size = UDim2.fromOffset(40, 28), Position = UDim2.fromOffset(10, 35), Text = "−", TextSize = 20 }, row)

	local box = make("TextBox", {
		Size = UDim2.new(1, -120, 0, 28),
		Position = UDim2.fromOffset(56, 35),
		BackgroundColor3 = BTN_BG,
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = ACCENT,
	}, row)
	corner(box, UDim.new(0, 8))

	local plus = button({
		Size = UDim2.fromOffset(40, 28),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 35),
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

makeValueRow(4,  "🏃 Velocidad", "speed", "speedOn", 6,  0, 500)
makeValueRow(78, "🦘 Salto",     "jump",  "jumpOn",  20, 0, 600)

-- Fila: apuntado moderado a cabeza de enemigos + antenita solo a enemigos
local aimRow = make("Frame", {
	Size = UDim2.new(1, -20, 0, 98),
	Position = UDim2.fromOffset(10, 152),
	BackgroundColor3 = ROW_BG,
}, viewMain)
corner(aimRow)
label({ Size = UDim2.new(1, -90, 0, 24), Position = UDim2.fromOffset(10, 3), Text = "🎯 Aim Preciso Cabeza" }, aimRow)

local aimToggle = button({
	Size = UDim2.fromOffset(64, 22),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 4),
	TextSize = 13,
}, aimRow)

local antennaBtn = button({
	Size = UDim2.new(0.5, -12, 0, 22),
	Position = UDim2.fromOffset(10, 28),
	TextSize = 11,
}, aimRow)

local lockBtn = button({
	Size = UDim2.new(0.5, -12, 0, 22),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 28),
	TextSize = 11,
}, aimRow)

local fireBtn = button({
	Size = UDim2.new(1, -20, 0, 22),
	Position = UDim2.fromOffset(10, 53),
	TextSize = 11,
}, aimRow)

local targetStatusLbl = label({
	Size = UDim2.new(1, -20, 0, 16),
	Position = UDim2.fromOffset(10, 78),
	Text = "Apunta con la cosita redonda a un enemigo visible",
	TextSize = 11,
	TextColor3 = Color3.fromRGB(185, 195, 215),
	TextTruncate = Enum.TextTruncate.AtEnd,
}, aimRow)

local lockedTarget

local function clearLockedTarget()
	lockedTarget = nil
	if state.aimOn then
		targetStatusLbl.Text = "Apunta con la cosita redonda a un enemigo visible"
	else
		targetStatusLbl.Text = "Aim desactivado"
	end
end

local function refreshAim()
	aimToggle.Text = state.aimOn and "ON" or "OFF"
	aimToggle.BackgroundColor3 = state.aimOn and ON_COLOR or OFF_COLOR
	antennaBtn.Text = state.antennaOn and "📡 Antenita: ON" or "📡 Antenita: OFF"
	antennaBtn.BackgroundColor3 = state.antennaOn and ON_COLOR or BTN_BG
	lockBtn.Text = state.strongLock and "Pegado: Fuerte" or "Pegado: Suave"
	fireBtn.Text = state.autoFireOnTap and "AutoDisparo: ON" or "AutoDisparo: OFF"
	fireBtn.BackgroundColor3 = state.autoFireOnTap and ON_COLOR or BTN_BG
end

aimToggle.Activated:Connect(function()
	state.aimOn = not state.aimOn
	refreshAim()
	if state.aimOn then
		targetStatusLbl.Text = "Apunta con la cosita redonda a un enemigo visible"
	else
		clearLockedTarget()
	end
end)
antennaBtn.Activated:Connect(function()
	state.antennaOn = not state.antennaOn
	refreshAim()
end)
lockBtn.Activated:Connect(function()
	state.strongLock = not state.strongLock
	refreshAim()
end)
fireBtn.Activated:Connect(function()
	state.autoFireOnTap = not state.autoFireOnTap
	refreshAim()
end)
refreshAim()

--------------------------------------------------------------------
-- Fila: Skin por usuario + Observar jugador
--------------------------------------------------------------------
local socialRow = make("Frame", {
	Size = UDim2.new(1, -20, 0, 96),
	Position = UDim2.fromOffset(10, 254),
	BackgroundColor3 = ROW_BG,
}, viewMain)
corner(socialRow)

label({
	Size = UDim2.new(1, -20, 0, 20),
	Position = UDim2.fromOffset(10, 3),
	Text = "🎭 Skin de usuario y Vista",
	TextSize = 13,
	Font = Enum.Font.GothamBold,
}, socialRow)

local skinInput = make("TextBox", {
	Size = UDim2.new(0.62, -12, 0, 26),
	Position = UDim2.fromOffset(10, 25),
	BackgroundColor3 = BTN_BG,
	PlaceholderText = "Usuario o UserId",
	PlaceholderColor3 = Color3.fromRGB(150, 155, 175),
	ClearTextOnFocus = false,
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	TextColor3 = WHITE,
}, socialRow)
corner(skinInput, UDim.new(0, 7))

local applySkinBtn = button({
	Size = UDim2.new(0.38, -12, 0, 26),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 25),
	Text = "Aplicar",
	TextSize = 12,
}, socialRow)

local specCycleBtn = button({
	Size = UDim2.new(0.62, -12, 0, 24),
	Position = UDim2.fromOffset(10, 56),
	Text = "👁️ Observar: OFF",
	TextSize = 11,
}, socialRow)

local specResetBtn = button({
	Size = UDim2.new(0.38, -12, 0, 24),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 56),
	Text = "Mi vista",
	TextSize = 11,
}, socialRow)

local socialStatus = label({
	Size = UDim2.new(1, -20, 0, 14),
	Position = UDim2.fromOffset(10, 81),
	Text = "Escribe un usuario o UserId para probar skin",
	TextSize = 10,
	TextColor3 = Color3.fromRGB(180, 190, 210),
	TextTruncate = Enum.TextTruncate.AtEnd,
}, socialRow)

local function applyUserSkin(queryText)
	local hum = humanoid or (player.Character and player.Character:FindFirstChildOfClass("Humanoid"))
	if not hum then
		socialStatus.Text = "Espera a tener personaje activo"
		return
	end
	local trimmed = string.gsub(tostring(queryText or ""), "^%s*(.-)%s*$", "%1")
	if trimmed == "" then
		socialStatus.Text = "Escribe un nombre o UserId"
		return
	end

	socialStatus.Text = "Cargando skin..."
	task.spawn(function()
		local userId = tonumber(trimmed)
		if not userId then
			local okId, resId = pcall(function()
				return Players:GetUserIdFromNameAsync(trimmed)
			end)
			if okId and resId then
				userId = resId
			end
		end

		if not userId then
			socialStatus.Text = "Usuario no encontrado"
			return
		end

		local okDesc, desc = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(userId)
		end)
		if not okDesc or not desc then
			socialStatus.Text = "No se pudo obtener el avatar"
			return
		end

		local okApply = pcall(function()
			hum:ApplyDescription(desc)
		end)
		if okApply then
			socialStatus.Text = "Skin aplicada (" .. tostring(userId) .. ")"
		else
			socialStatus.Text = "El juego bloqueó el cambio de skin"
		end
	end)
end

applySkinBtn.Activated:Connect(function()
	applyUserSkin(skinInput.Text)
end)

local specIndex = 0
local function resetCameraToSelf()
	state.spectating = false
	specCycleBtn.Text = "👁️ Observar: OFF"
	specCycleBtn.BackgroundColor3 = BTN_BG
	local cam = workspace.CurrentCamera
	local hum = humanoid or (player.Character and player.Character:FindFirstChildOfClass("Humanoid"))
	if cam and hum then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = hum
	end
	socialStatus.Text = "Vista devuelta a tu personaje"
end

specCycleBtn.Activated:Connect(function()
	local others = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then
			table.insert(others, p)
		end
	end
	if #others == 0 then
		socialStatus.Text = "No hay otros jugadores disponibles"
		return
	end
	specIndex = (specIndex % #others) + 1
	local targetPlr = others[specIndex]
	local targetHum = targetPlr.Character:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	if cam and targetHum then
		state.spectating = true
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = targetHum
		specCycleBtn.Text = "👁️ " .. targetPlr.DisplayName
		specCycleBtn.BackgroundColor3 = ON_COLOR
		socialStatus.Text = "Observando a " .. targetPlr.Name
	end
end)

specResetBtn.Activated:Connect(resetCameraToSelf)

-- Fila: abrir lista de huevos
local eggsBtn = button({
	Size = UDim2.new(1, -20, 0, 38),
	Position = UDim2.fromOffset(10, 356),
	Text = "🥚 Teletransporte a huevos",
	BackgroundColor3 = ROW_BG,
}, viewMain)
stroke(eggsBtn, ACCENT, 1)

--------------------------------------------------------------------
-- Vista: lista de huevos + punto de inicio
--------------------------------------------------------------------
local backBtn = button({ Size = UDim2.fromOffset(76, 28), Position = UDim2.fromOffset(8, 4), Text = "← Volver", TextSize = 13 }, viewEggs)
local reloadBtn = button({
	Size = UDim2.fromOffset(78, 28),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 4),
	Text = "↻ Buscar",
	TextSize = 13,
}, viewEggs)

local homeBar = make("Frame", {
	Size = UDim2.new(1, -16, 0, 30),
	Position = UDim2.fromOffset(8, 36),
	BackgroundColor3 = ROW_BG,
}, viewEggs)
corner(homeBar, UDim.new(0, 8))

local saveHomeBtn = button({
	Size = UDim2.new(0.42, -4, 1, -4),
	Position = UDim2.fromOffset(2, 2),
	Text = "📍 Guardar",
	TextSize = 12,
}, homeBar)

local goHomeBtn = button({
	Size = UDim2.new(0.30, -4, 1, -4),
	Position = UDim2.new(0.42, 2, 0, 2),
	Text = "↩ Inicio",
	TextSize = 12,
}, homeBar)

local autoReturnBtn = button({
	Size = UDim2.new(0.28, -4, 1, -4),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -2, 0, 2),
	TextSize = 11,
}, homeBar)

local function refreshHomeUI()
	saveHomeBtn.BackgroundColor3 = state.homeCFrame and ACCENT or BTN_BG
	saveHomeBtn.TextColor3 = state.homeCFrame and BG or WHITE
	autoReturnBtn.Text = state.returnOnEgg and "Auto↩: ON" or "Auto↩: OFF"
	autoReturnBtn.BackgroundColor3 = state.returnOnEgg and ON_COLOR or OFF_COLOR
end

saveHomeBtn.Activated:Connect(function()
	if saveHomePoint() then
		refreshHomeUI()
	end
end)

goHomeBtn.Activated:Connect(function()
	returnToHome()
end)

autoReturnBtn.Activated:Connect(function()
	state.returnOnEgg = not state.returnOnEgg
	if not state.returnOnEgg then
		state.watchingEgg = false
	end
	refreshHomeUI()
end)
refreshHomeUI()

local list = make("ScrollingFrame", {
	Size = UDim2.new(1, -20, 1, -74),
	Position = UDim2.fromOffset(10, 70),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = ACCENT,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, viewEggs)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local function getTargetCFrame(obj)
	if obj:IsA("BasePart") then
		return obj.CFrame
	elseif obj:IsA("Model") then
		return obj:GetPivot()
	end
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

	local color = (rarityEntry and rarityEntry.color) or WHITE
	local habitat = obj:GetAttribute("Habitat")
	local sub = labels[2] or (labels[1] ~= title and labels[1]) or ""
	if habitat then
		sub = (sub ~= "" and (sub .. "  ·  ") or "") .. "Hábitat " .. tostring(habitat)
	end
	if sub == "" then
		sub = obj.Name .. "  ·  Tocar para ir"
	end

	return title, color, sub, (typeof(idx) == "number" and idx or 0)
end

local function looksLikeEggInstance(inst)
	local lower = string.lower(inst.Name)
	if string.find(lower, "egg") or string.find(lower, "huevo") then
		return true
	end
	for attrName, _ in pairs(inst:GetAttributes()) do
		local aLower = string.lower(attrName)
		if string.find(aLower, "egg") or string.find(aLower, "huevo") then
			return true
		end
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
			if item:IsA("Tool") then
				initialTools[item] = true
			end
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

local function teleportTo(obj)
	local root = rootPart()
	local cf = getTargetCFrame(obj)
	if not root or not cf or not obj.Parent then return end

	if not state.homeCFrame then
		state.homeCFrame = root.CFrame
		refreshHomeUI()
	end

	local pos = cf.Position + Vector3.new(4, 3, 0)
	teleportCFrame(CFrame.lookAt(pos, Vector3.new(cf.Position.X, pos.Y, cf.Position.Z)))
	beginEggReturnWatch(obj)
end

local function findEggsInWorkspace()
	local results = {}
	local seen = {}

	local function addCandidate(inst)
		if seen[inst] then return end
		if inst:IsA("BasePart") or inst:IsA("Model") then
			if getTargetCFrame(inst) then
				seen[inst] = true
				table.insert(results, inst)
			end
		end
	end

	for _, folderName in ipairs({ "Eggs", "Egg", "Huevos", "Huevo", "SpawnedEggs", "EggSpawns" }) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				addCandidate(child)
			end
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
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end

	local rawEggs = findEggsInWorkspace()
	if #rawEggs == 0 then
		label({
			Size = UDim2.new(1, 0, 0, 50),
			Text = "No se detectaron huevos en el mapa.",
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, list)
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

	for i, itemData in ipairs(entries) do
		local item = button({
			Size = UDim2.new(1, -6, 0, 46),
			BackgroundColor3 = ROW_BG,
			Text = "",
			LayoutOrder = i,
		}, list)
		stroke(item, itemData.color, 1.5)
		label({
			Size = UDim2.new(1, -16, 0, 22),
			Position = UDim2.fromOffset(8, 3),
			Text = itemData.title,
			Font = Enum.Font.GothamBold,
			TextColor3 = itemData.color,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, item)
		label({
			Size = UDim2.new(1, -16, 0, 18),
			Position = UDim2.fromOffset(8, 24),
			Text = itemData.sub,
			TextSize = 12,
			TextColor3 = Color3.fromRGB(190, 190, 210),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, item)
		item.Activated:Connect(function() teleportTo(itemData.obj) end)
	end
end

eggsBtn.Activated:Connect(function()
	viewMain.Visible = false
	viewEggs.Visible = true
	refreshHomeUI()
	fillEggs()
end)
backBtn.Activated:Connect(function()
	viewEggs.Visible = false
	viewMain.Visible = true
end)
reloadBtn.Activated:Connect(fillEggs)

--------------------------------------------------------------------
-- Filtro estricto de enemigos (excluye compañeros / aliados)
--------------------------------------------------------------------
local function hasAllyKeyword(str)
	if typeof(str) ~= "string" then return false end
	local l = string.lower(str)
	return string.find(l, "ally") ~= nil
		or string.find(l, "friend") ~= nil
		or string.find(l, "aliado") ~= nil
		or string.find(l, "compa") ~= nil
		or string.find(l, "teammate") ~= nil
		or string.find(l, "squad") ~= nil
		or string.find(l, "friendly") ~= nil
end

local function isSameTeamPlayer(otherPlayer)
	if not otherPlayer or otherPlayer == player then return true end

	if player.Team and otherPlayer.Team then
		return player.Team == otherPlayer.Team
	end

	if player.TeamColor and otherPlayer.TeamColor
		and player.TeamColor ~= BrickColor.new("White")
		and otherPlayer.TeamColor ~= BrickColor.new("White") then
		return player.TeamColor == otherPlayer.TeamColor
	end

	local myTeamAttr = player:GetAttribute("Team") or player:GetAttribute("Squad") or player:GetAttribute("Side") or player:GetAttribute("Faction")
	local otherTeamAttr = otherPlayer:GetAttribute("Team") or otherPlayer:GetAttribute("Squad") or otherPlayer:GetAttribute("Side") or otherPlayer:GetAttribute("Faction")
	if myTeamAttr ~= nil and otherTeamAttr ~= nil and tostring(myTeamAttr) == tostring(otherTeamAttr) then
		return true
	end

	return false
end

local function hasAllyVisualOrTag(model)
	if not model then return false end
	local myTeamColor = player.TeamColor and player.TeamColor.Color

	for _, desc in ipairs(model:GetDescendants()) do
		if hasAllyKeyword(desc.Name) then
			return true
		end
		if desc:IsA("TextLabel") or desc:IsA("TextButton") then
			if hasAllyKeyword(desc.Text) then
				return true
			end
		elseif desc:IsA("Highlight") then
			if myTeamColor and (desc.FillColor - myTeamColor).Magnitude < 0.15 then
				return true
			end
		end
	end
	return false
end

local function isAllyInstance(inst)
	if not inst or inst == player.Character then return true end
	local curr = inst
	local myTeamName = player.Team and player.Team.Name
	local myTeamAttr = player:GetAttribute("Team") or player:GetAttribute("Squad") or player:GetAttribute("Side") or player:GetAttribute("Faction")

	while curr and curr ~= workspace do
		if hasAllyKeyword(curr.Name) then
			return true
		end
		local teamAttr = curr:GetAttribute("Team") or curr:GetAttribute("TeamColor") or curr:GetAttribute("Squad") or curr:GetAttribute("Side") or curr:GetAttribute("Faction")
		if teamAttr ~= nil then
			if myTeamName and tostring(teamAttr) == myTeamName then
				return true
			end
			if myTeamAttr ~= nil and tostring(teamAttr) == tostring(myTeamAttr) then
				return true
			end
		end
		if curr:GetAttribute("Ally") == true or curr:GetAttribute("Friendly") == true or curr:GetAttribute("Teammate") == true then
			return true
		end
		curr = curr.Parent
	end

	if inst:IsA("Model") and hasAllyVisualOrTag(inst) then
		return true
	end

	return false
end

local function enemyHeadCandidates(rootPos)
	local out = {}
	local ignore = { player.Character }
	local seenModels = {}

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and not isSameTeamPlayer(p) then
			local c = p.Character
			local r = c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local head = c and c:FindFirstChild("Head")
			if r and h and h.Health > 0 and head and head:IsA("BasePart") and not isAllyInstance(c) then
				seenModels[c] = true
				table.insert(ignore, c)
				table.insert(out, {
					model = c,
					root = r,
					head = head,
					name = p.DisplayName,
					player = p,
					dist = (head.Position - rootPos).Magnitude,
				})
			end
		end
	end

	for _, folderName in ipairs({ "Jefes", "Bosses", "Enemies", "NPCs" }) do
		local folder = workspace:FindFirstChild(folderName)
		if folder and not isAllyInstance(folder) then
			for _, m in ipairs(folder:GetChildren()) do
				if not seenModels[m] and m:IsA("Model") and not isAllyInstance(m) then
					local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
					local h = m:FindFirstChildOfClass("Humanoid")
					local head = m:FindFirstChild("Head")
					if r and (not h or h.Health > 0) and head and head:IsA("BasePart") then
						seenModels[m] = true
						table.insert(ignore, m)
						table.insert(out, {
							model = m,
							root = r,
							head = head,
							name = m.Name,
							player = nil,
							dist = (head.Position - rootPos).Magnitude,
						})
					end
				end
			end
		end
	end

	return out, ignore
end

local function isEnemyCandidateStillValid(cand)
	if not cand or not cand.model or not cand.model.Parent or not cand.head or not cand.head.Parent then
		return false
	end
	if cand.player and isSameTeamPlayer(cand.player) then
		return false
	end
	if isAllyInstance(cand.model) then
		return false
	end
	local h = cand.model:FindFirstChildOfClass("Humanoid")
	if h and h.Health <= 0 then
		return false
	end
	local r = rootPart()
	if not r then return false end
	local d = (cand.head.Position - r.Position).Magnitude
	if d > AIM_MAX_DISTANCE * 1.1 then
		return false
	end
	cand.dist = d
	return true
end

--------------------------------------------------------------------
-- Antenitas (SOLO hacia enemigos)
--------------------------------------------------------------------
local antennaLayer = make("Frame", {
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
	local line = make("Frame", {
		Size = UDim2.fromOffset(2, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = ANTENNA_C,
		BorderSizePixel = 0,
		BackgroundTransparency = 0.2,
		Visible = false,
	}, antennaLayer)
	local tag = label({
		Size = UDim2.fromOffset(110, 14),
		AnchorPoint = Vector2.new(0.5, 1),
		TextSize = 10,
		Font = Enum.Font.GothamBold,
		TextColor3 = ANTENNA_C,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.3,
		Visible = false,
	}, antennaLayer)
	entry = { line = line, tag = tag }
	tracerPool[idx] = entry
	return entry
end

local function hideAllTracers()
	antennaLayer.Visible = false
	for _, entry in ipairs(tracerPool) do
		entry.line.Visible = false
		entry.tag.Visible = false
	end
end

local function updateAntennas(cam, enemyList, activeHead)
	if not state.antennaOn or not cam then
		hideAllTracers()
		return
	end
	antennaLayer.Visible = true
	local screenSize = cam.ViewportSize
	local origin2D = Vector2.new(screenSize.X * 0.5, screenSize.Y * 0.85)

	local maxCount = math.max(#tracerPool, #enemyList)
	for i = 1, maxCount do
		local entry = getTracer(i)
		local obj = enemyList[i]
		if not obj then
			entry.line.Visible = false
			entry.tag.Visible = false
		else
			local scr, onScreen = cam:WorldToViewportPoint(obj.head.Position)
			if not onScreen or scr.Z <= 0 then
				entry.line.Visible = false
				entry.tag.Visible = false
			else
				local target2D = Vector2.new(scr.X, scr.Y)
				local delta = target2D - origin2D
				local distPx = delta.Magnitude
				if distPx < 4 then
					entry.line.Visible = false
					entry.tag.Visible = false
				else
					local isLocked = (activeHead == obj.head)
					local col = isLocked and LOCK_RED or ANTENNA_C
					entry.line.Visible = true
					entry.line.BackgroundColor3 = col
					entry.line.Size = UDim2.fromOffset(distPx, isLocked and 2.5 or 1.5)
					entry.line.Position = UDim2.fromOffset((origin2D.X + target2D.X) * 0.5, (origin2D.Y + target2D.Y) * 0.5)
					entry.line.Rotation = math.deg(math.atan2(delta.Y, delta.X))

					entry.tag.Visible = true
					entry.tag.TextColor3 = col
					entry.tag.Position = UDim2.fromOffset(target2D.X, math.max(16, target2D.Y - 8))
					entry.tag.Text = obj.name .. " " .. math.floor(obj.dist) .. "m"
				end
			end
		end
	end
end

--------------------------------------------------------------------
-- Cosita redonda / mirilla y fijado moderado solo a cabeza de enemigo
--------------------------------------------------------------------
local reticle = make("Frame", {
	Size = UDim2.fromOffset(12, 12),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 5,
}, gui)
corner(reticle, UDim.new(1, 0))
local reticleStroke = stroke(reticle, LOCK_RED, 1.5)

local dot = make("Frame", {
	Size = UDim2.fromOffset(6, 6),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = LOCK_RED,
}, reticle)
corner(dot, UDim.new(1, 0))

local reticleText = label({
	Size = UDim2.fromOffset(170, 16),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 1, 3),
	TextSize = 11,
	Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextStrokeTransparency = 0.25,
}, reticle)

local isEngaging = false
local lastAutoFire = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function isHeadVisibleFrom(originPos, headPart, ignoreList)
	rayParams.FilterDescendantsInstances = ignoreList
	local dir = headPart.Position - originPos
	local res = workspace:Raycast(originPos, dir, rayParams)
	return res == nil or res.Instance:IsDescendantOf(headPart.Parent)
end

local function pickVisibleEnemyUnderCrosshair(cam, originPos, listCandidates, ignore)
	if not cam then return nil end
	local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
	local bestCand, bestScreenDist

	for _, cand in ipairs(listCandidates) do
		if cand.dist <= AIM_MAX_DISTANCE and isHeadVisibleFrom(originPos, cand.head, ignore) then
			local scr, onScreen = cam:WorldToViewportPoint(cand.head.Position)
			if onScreen and scr.Z > 0 then
				local screenDist = (Vector2.new(scr.X, scr.Y) - center).Magnitude
				if screenDist <= CROSSHAIR_LOCK_RADIUS then
					if not bestScreenDist or screenDist < bestScreenDist then
						bestCand, bestScreenDist = cand, screenDist
					end
				end
			end
		end
	end

	return bestCand
end

UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		isEngaging = true
	end
end)

UIS.InputEnded:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		isEngaging = false
	end
end)

local function equippedWeapon()
	local c = player.Character
	if not c then return nil end
	for _, t in ipairs(c:GetChildren()) do
		if t:IsA("Tool") then
			return t
		end
	end
	return nil
end

local function weaponRange(tool)
	if not tool then return AIM_MAX_DISTANCE end
	local i = tool:GetAttribute("WeaponIndex")
	local w = Config and Config.Weapons and i and Config.Weapons[i]
	return (w and w.range) or AIM_MAX_DISTANCE
end

local autoRotateOff = false
local function releaseAim()
	reticle.Visible = false
	if autoRotateOff and humanoid then
		humanoid.AutoRotate = true
	end
	autoRotateOff = false
end

local function updatePreciseEnemyHeadAim()
	local c = player.Character
	local tool = equippedWeapon()
	local root = rootPart()
	local cam = workspace.CurrentCamera
	if not c or not root or not humanoid then
		releaseAim()
		hideAllTracers()
		return
	end

	local listCandidates, ignore = enemyHeadCandidates(root.Position)

	if not state.aimOn then
		releaseAim()
		updateAntennas(cam, listCandidates, nil)
		return
	end

	local originPos = (cam and cam.CFrame.Position) or (root.Position + Vector3.new(0, 1.5, 0))

	if lockedTarget and not isEnemyCandidateStillValid(lockedTarget) then
		clearLockedTarget()
	end

	if not lockedTarget then
		local aimedEnemy = pickVisibleEnemyUnderCrosshair(cam, originPos, listCandidates, ignore)
		if aimedEnemy then
			lockedTarget = aimedEnemy
			targetStatusLbl.Text = "Enemigo: " .. aimedEnemy.name .. " (Cabeza)"
		end
	end

	local active = (lockedTarget and isEnemyCandidateStillValid(lockedTarget)) and lockedTarget or nil
	updateAntennas(cam, listCandidates, active and active.head or nil)

	if not active then
		releaseAim()
		return
	end

	local visible = isHeadVisibleFrom(originPos, active.head, ignore)
	if not visible then
		clearLockedTarget()
		releaseAim()
		return
	end

	if not autoRotateOff then
		humanoid.AutoRotate = false
		autoRotateOff = true
	end

	local headPos = active.head.Position
	local alpha = state.strongLock and 1.0 or 0.45
	local desiredRootCF = CFrame.lookAt(root.Position, Vector3.new(headPos.X, root.Position.Y, headPos.Z))
	root.CFrame = alpha >= 1 and desiredRootCF or root.CFrame:Lerp(desiredRootCF, alpha)

	if cam then
		local desiredCamCF = CFrame.lookAt(cam.CFrame.Position, headPos)
		cam.CFrame = alpha >= 1 and desiredCamCF or cam.CFrame:Lerp(desiredCamCF, alpha)

		reticle.Visible = true
		reticle.Position = UDim2.fromScale(0.5, 0.5)
		local inRange = active.dist <= weaponRange(tool)
		local col = inRange and LOCK_RED or WHITE
		reticleStroke.Color = col
		dot.BackgroundColor3 = col
		reticleText.TextColor3 = col
		reticleText.Text = "🎯 " .. active.name .. "  " .. math.floor(active.dist) .. "m"
	end

	targetStatusLbl.Text = "Enemigo: " .. active.name .. "  ·  " .. math.floor(active.dist) .. "m"

	if tool and state.autoFireOnTap and active.dist <= weaponRange(tool) then
		local now = os.clock()
		if now - lastAutoFire >= 0.08 then
			lastAutoFire = now
			pcall(function()
				tool:Activate()
			end)
		end
	end
end

pcall(function() RunService:UnbindFromRenderStep(BIND_NAME) end)
RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, updatePreciseEnemyHeadAim)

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
