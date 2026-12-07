-- ⚡ MINI HUB - ESP Players + ESP NPCs + Fly (tecla configurável, trava ao digitar) + Aba Jogadores (ver câmera)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local espEnabled = false
local espObjects = {}

-- CONFIG ESP
local DIST_PLAYERS = 900
local DIST_NPCS    = 900
local COR_ESP = Color3.fromRGB(0, 150, 0)

-- ⚡ CONFIG DE PERFORMANCE DO NPC ESP
local NPC_MAX = 60              -- máx de NPCs com ESP ao mesmo tempo
local NPC_UPDATE_LABEL = 0.25   -- intervalo de update dos labels (s)
local NPC_SCAN_CHUNK = 2000     -- objetos analisados por ciclo do scan
local NPC_SCAN_INTERVAL = 1     -- segundos entre ciclos de scan

-- ⚡ ESTADO DO FLY / TECLA
local flyKey = Enum.KeyCode.LeftAlt -- tecla padrão do fly (muda pelo botão "Tecla do Fly" no menu)
local listeningKey = false          -- true enquanto o botão de tecla está esperando você apertar uma tecla

-- 👁 ESTADO DA CÂMERA (aba Jogadores)
local spectatingPlayer = nil

-- TEMA
local THEME = {
    bg        = Color3.fromRGB(10, 10, 13),
    bgLight   = Color3.fromRGB(18, 17, 20),
    card      = Color3.fromRGB(22, 20, 24),
    accent    = Color3.fromRGB(255, 176, 0),   -- amarelo/âmbar
    accentDim = Color3.fromRGB(214, 84, 16),   -- laranja
    red       = Color3.fromRGB(200, 30, 35),   -- vermelho (fim dos degradês)
    text      = Color3.fromRGB(245, 245, 245), -- branco
    textDim   = Color3.fromRGB(150, 144, 140),
    danger    = Color3.fromRGB(235, 55, 60),
    border    = Color3.fromRGB(60, 46, 42),    -- contorno discreto dos frames
    track     = Color3.fromRGB(38, 34, 36),    -- trilho dos sliders
    off       = Color3.fromRGB(46, 42, 46),    -- toggle desligado
    green     = Color3.fromRGB(22, 105, 55),   -- botão "Ver" (verde escuro)
    greenLight= Color3.fromRGB(48, 170, 95),
    redDark   = Color3.fromRGB(140, 24, 30),   -- botão "Parar" (vermelho escuro)
    redLight  = Color3.fromRGB(235, 70, 70),
}

local function GetChar() return LocalPlayer.Character end
local function GetRoot() local c = GetChar() return c and c:FindFirstChild("HumanoidRootPart") end

local function Corner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = obj
    return c
end

-- 🎨 Contorno SOMENTE na borda do frame (ApplyStrokeMode = Border), nunca no texto
local function Stroke(obj, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Color = color or THEME.border
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.Parent = obj
    return s
end

-- 🎨 Degradê (aplicar só em frames sem texto)
local function Gradient(obj, c1, c2, rotation)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c1, c2)
    g.Rotation = rotation or 0
    g.Parent = obj
    return g
end

local function notify(title, text)
    pcall(function()
        game.StarterGui:SetCore("SendNotification", {Title = title, Text = text, Duration = 3})
    end)
end

-- Nome amigável das teclas
local KEY_NAMES = {
    LeftAlt = "Alt Esq", RightAlt = "Alt Dir",
    LeftControl = "Ctrl Esq", RightControl = "Ctrl Dir",
    LeftShift = "Shift Esq", RightShift = "Shift Dir",
}
local function KeyName(key)
    return KEY_NAMES[key.Name] or key.Name
end

-- ============================================================
-- GUI
-- ============================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MiniHub"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
local ok = pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not ok then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local MIN_W, MAX_W = 240, 500

local MainFrame = Instance.new("Frame")
MainFrame.Parent = ScreenGui
MainFrame.BackgroundColor3 = THEME.bg
MainFrame.BorderSizePixel = 0
MainFrame.Position = UDim2.new(0, 12, 0.5, -130)
MainFrame.Size = UDim2.new(0, 280, 0, 280)
MainFrame.AutomaticSize = Enum.AutomaticSize.Y
MainFrame.Active = true
Corner(MainFrame, 14)
MainFrame.BackgroundColor3 = Color3.new(1, 1, 1)
Gradient(MainFrame, Color3.fromRGB(30, 20, 16), Color3.fromRGB(8, 8, 11), 90)
local mainStroke = Stroke(MainFrame, Color3.new(1, 1, 1), 1.5)
Gradient(mainStroke, THEME.accent, THEME.red, 45)

local Title = Instance.new("TextLabel")
Title.Parent = MainFrame
Title.BackgroundTransparency = 1
Title.Size = UDim2.new(1, 0, 0, 42)
Title.Font = Enum.Font.GothamBold
Title.Text = "  ⚡ KMB HACKER"
Title.TextColor3 = THEME.accent
Title.TextSize = 17
Title.TextXAlignment = Enum.TextXAlignment.Left

local TitleLine = Instance.new("Frame")
TitleLine.Parent = MainFrame
TitleLine.BackgroundColor3 = Color3.new(1, 1, 1)
TitleLine.BorderSizePixel = 0
TitleLine.Position = UDim2.new(0, 14, 0, 37)
TitleLine.Size = UDim2.new(1, -28, 0, 1)
Corner(TitleLine, 1)
Gradient(TitleLine, THEME.accent, THEME.red, 0)

-- Drag
do
    local dragging = false
    local dragStart, startPos
    Title.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end)
end

-- RESIZE
do
    local EDGE = 8
    local resizing = false
    local resRight, resLeft = false, false
    local startMouse, startSize, startPos

    local function nearEdge(mousePos)
        local absPos = MainFrame.AbsolutePosition
        local absSize = MainFrame.AbsoluteSize
        local right = mousePos.X >= absPos.X + absSize.X - EDGE and mousePos.X <= absPos.X + absSize.X + 4
        local left = mousePos.X <= absPos.X + EDGE and mousePos.X >= absPos.X - 4
        return right, left
    end

    UserInputService.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        local mousePos = UserInputService:GetMouseLocation()
        local r, l = nearEdge(mousePos)
        if r or l then
            resizing = true
            resRight, resLeft = r, l
            startMouse = mousePos
            startSize = MainFrame.AbsoluteSize
            startPos = MainFrame.AbsolutePosition
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if resizing and input.UserInputType == Enum.UserInputType.MouseMovement then
            local mousePos = UserInputService:GetMouseLocation()
            local dx = mousePos.X - startMouse.X
            local newW = startSize.X
            local newX = startPos.X
            if resRight then
                newW = math.clamp(startSize.X + dx, MIN_W, MAX_W)
            elseif resLeft then
                newW = math.clamp(startSize.X - dx, MIN_W, MAX_W)
                newX = startPos.X + (startSize.X - newW)
            end
            MainFrame.Size = UDim2.new(0, newW, 0, startSize.Y)
            MainFrame.Position = UDim2.new(0, newX, 0, startPos.Y)
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
    end)
end

local CloseBtn = Instance.new("TextButton")
CloseBtn.Parent = Title
CloseBtn.BackgroundColor3 = THEME.card
CloseBtn.BorderSizePixel = 0
CloseBtn.Position = UDim2.new(1, -60, 0, 10)
CloseBtn.Size = UDim2.new(0, 24, 0, 22)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Text = "❌"
CloseBtn.TextColor3 = THEME.danger
CloseBtn.BackgroundTransparency = 0.4
CloseBtn.TextSize = 12
Corner(CloseBtn, 8)
Stroke(CloseBtn, THEME.danger, 1)

local MinBtn = Instance.new("TextButton")
MinBtn.Parent = Title
MinBtn.BackgroundColor3 = THEME.card
MinBtn.BackgroundTransparency = 0.4
MinBtn.BorderSizePixel = 0
MinBtn.Position = UDim2.new(1, -32, 0, 10)
MinBtn.Size = UDim2.new(0, 24, 0, 22)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.Text = "—"
MinBtn.TextColor3 = THEME.textDim
MinBtn.TextSize = 12
Corner(MinBtn, 8)
Stroke(MinBtn, THEME.border, 1)

local OrbBtn = Instance.new("TextButton")
OrbBtn.Parent = ScreenGui
OrbBtn.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
OrbBtn.BorderSizePixel = 0
OrbBtn.Size = UDim2.new(0, 44, 0, 44)
OrbBtn.Position = UDim2.new(0, 12, 0, 200)
OrbBtn.Text = "⚡"
OrbBtn.TextSize = 22
OrbBtn.Font = Enum.Font.GothamBold
OrbBtn.TextColor3 = THEME.accent
OrbBtn.Visible = false
OrbBtn.Active = true
OrbBtn.Draggable = true
local orbCorner = Corner(OrbBtn, 40)
orbCorner.CornerRadius = UDim.new(1, 0)
local orbStroke = Stroke(OrbBtn, Color3.new(1, 1, 1), 2.5)
Gradient(orbStroke, THEME.accent, THEME.red, 45)

MinBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = false
    OrbBtn.Visible = true
end)
OrbBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = true
    OrbBtn.Visible = false
end)

-- ============================================================
-- COMPONENTES
-- ============================================================
-- ✅ Retorna (botão, setState). setState(true/false) muda o toggle por código
-- (visual + callback), usado pelo atalho do fly.
local function CreateToggle(parent, text, callback)
    local btn = Instance.new("TextButton")
    btn.Parent = parent
    btn.BackgroundColor3 = THEME.card
    btn.BorderSizePixel = 0
    btn.Size = UDim2.new(1, 0, 0, 38)
    btn.Font = Enum.Font.Gotham
    btn.Text = ""
    btn.AutoButtonColor = false
    Corner(btn, 10)

    local label = Instance.new("TextLabel")
    label.Parent = btn
    label.BackgroundTransparency = 1
    label.Position = UDim2.new(0, 12, 0, 0)
    label.Size = UDim2.new(1, -70, 1, 0)
    Stroke(btn, THEME.border, 1)
    label.Font = Enum.Font.Gotham
    label.Text = text
    label.TextColor3 = THEME.text
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left

    local sw = Instance.new("Frame")
    sw.Parent = btn
    sw.BackgroundColor3 = THEME.off
    sw.BorderSizePixel = 0
    sw.AnchorPoint = Vector2.new(1, 0.5)
    sw.Position = UDim2.new(1, -12, 0.5, 0)
    sw.Size = UDim2.new(0, 38, 0, 19)
    Corner(sw, 10)
    Stroke(sw, THEME.border, 1)

    local knob = Instance.new("Frame")
    knob.Parent = sw
    knob.BackgroundColor3 = THEME.textDim
    knob.BorderSizePixel = 0
    knob.Position = UDim2.new(0, 2, 0.5, -7.5)
    knob.Size = UDim2.new(0, 15, 0, 15)
    Corner(knob, 8)

    local enabled = false
    local function setState(value)
        enabled = value
        sw.BackgroundColor3 = enabled and THEME.accentDim or THEME.off
        knob.BackgroundColor3 = enabled and THEME.accent or THEME.textDim
        knob:TweenPosition(UDim2.new(enabled and 1 or 0, enabled and -17 or 2, 0.5, -7.5), Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 0.15, true)
        callback(enabled)
    end

    btn.MouseButton1Click:Connect(function()
        setState(not enabled)
    end)
    return btn, setState
end

local function CreateSlider(parent, text, min, max, default, callback)
    local Container = Instance.new("Frame")
    Container.Parent = parent
    Container.BackgroundColor3 = THEME.card
    Container.BorderSizePixel = 0
    Container.Size = UDim2.new(1, 0, 0, 54)
    Corner(Container, 10)
    Stroke(Container, THEME.border, 1)

    local Label = Instance.new("TextLabel")
    Label.Parent = Container
    Label.BackgroundTransparency = 1
    Label.Size = UDim2.new(1, -16, 0, 24)
    Label.Position = UDim2.new(0, 12, 0, 0)
    Label.Font = Enum.Font.Gotham
    Label.Text = text .. ": " .. default
    Label.TextColor3 = THEME.text
    Label.TextSize = 13
    Label.TextXAlignment = Enum.TextXAlignment.Left

    local Slider = Instance.new("TextButton")
    Slider.Parent = Container
    Slider.BackgroundColor3 = THEME.track
    Slider.BorderSizePixel = 0
    Slider.Position = UDim2.new(0, 12, 0, 32)
    Slider.Size = UDim2.new(1, -24, 0, 10)
    Slider.Text = ""
    Corner(Slider, 5)

    local Fill = Instance.new("Frame")
    Fill.Parent = Slider
    Fill.BackgroundColor3 = Color3.new(1, 1, 1)
    Fill.BorderSizePixel = 0
    Fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
    Corner(Fill, 5)
    Gradient(Fill, THEME.accent, THEME.red, 0)

    local function update(inputPos)
        local relativeX = math.clamp(inputPos.X - Slider.AbsolutePosition.X, 0, Slider.AbsoluteSize.X)
        local percent = relativeX / Slider.AbsoluteSize.X
        local value = math.floor(min + (max - min) * percent)
        Fill.Size = UDim2.new(percent, 0, 1, 0)
        Label.Text = text .. ": " .. value
        callback(value)
    end

    Slider.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            update(input.Position)
            local movedConn
            movedConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.Change then
                    update(input.Position)
                end
            end)
            local endedConn
            endedConn = UserInputService.InputEnded:Connect(function(endInput)
                if endInput.UserInputType == Enum.UserInputType.MouseButton1
                or endInput.UserInputType == Enum.UserInputType.Touch then
                    if movedConn then movedConn:Disconnect() end
                    if endedConn then endedConn:Disconnect() end
                end
            end)
        end
    end)

    callback(default)
    return Container
end

-- ⌨ Botão de escolher tecla: clica, aperta a tecla que quiser (ESC cancela)
local function CreateKeybind(parent, text, defaultKey, callback)
    local btn = Instance.new("TextButton")
    btn.Parent = parent
    btn.BackgroundColor3 = THEME.card
    btn.BorderSizePixel = 0
    btn.Size = UDim2.new(1, 0, 0, 38)
    btn.Font = Enum.Font.Gotham
    btn.Text = ""
    btn.AutoButtonColor = false
    Corner(btn, 10)

    local label = Instance.new("TextLabel")
    label.Parent = btn
    label.BackgroundTransparency = 1
    label.Position = UDim2.new(0, 12, 0, 0)
    label.Size = UDim2.new(1, -110, 1, 0)
    Stroke(btn, THEME.border, 1)
    label.Font = Enum.Font.Gotham
    label.Text = text
    label.TextColor3 = THEME.text
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left

    local keyBox = Instance.new("TextLabel")
    keyBox.Parent = btn
    keyBox.BackgroundColor3 = THEME.off
    keyBox.BorderSizePixel = 0
    keyBox.AnchorPoint = Vector2.new(1, 0.5)
    keyBox.Position = UDim2.new(1, -10, 0.5, 0)
    keyBox.Size = UDim2.new(0, 92, 0, 24)
    keyBox.Font = Enum.Font.GothamBold
    keyBox.Text = KeyName(defaultKey)
    keyBox.TextColor3 = THEME.accent
    keyBox.TextSize = 12
    Corner(keyBox, 8)
    Stroke(keyBox, THEME.accentDim, 1)

    local currentKey = defaultKey
    btn.MouseButton1Click:Connect(function()
        if listeningKey then return end
        listeningKey = true
        keyBox.Text = "Aperte..."
        local conn
        conn = UserInputService.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
            conn:Disconnect()
            if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Unknown then
                currentKey = input.KeyCode
                callback(currentKey)
                notify("Fly", "Tecla definida: " .. KeyName(currentKey))
            end
            keyBox.Text = KeyName(currentKey)
            -- espera 1 tick pra essa mesma tecla não ligar o fly sem querer
            task.defer(function() listeningKey = false end)
        end)
    end)

    return btn
end

-- ============================================================
-- ESP DE JOGADORES (verde) — usa DIST_PLAYERS
-- ============================================================
local function cleanupPlayer(player)
    local obj = espObjects[player]
    if obj then
        if obj.conn then obj.conn:Disconnect() end
        if obj.rconn then obj.rconn:Disconnect() end
        if obj.highlight then obj.highlight:Destroy() end
        if obj.label then obj.label:Destroy() end
        espObjects[player] = nil
    end
end

local function createESP(player)
    if player == LocalPlayer then return end
    cleanupPlayer(player)

    local highlight = Instance.new("Highlight")
    highlight.Name = "ESP_Highlight_" .. player.Name
    highlight.FillColor = COR_ESP
    highlight.OutlineColor = COR_ESP
    highlight.FillTransparency = 1
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Adornee = player.Character
    highlight.Parent = workspace.CurrentCamera

    local label = Instance.new("BillboardGui")
    label.AlwaysOnTop = true
    label.Size = UDim2.new(0, 150, 0, 22)
    label.StudsOffset = Vector3.new(0, 3.5, 0)
    label.MaxDistance = DIST_PLAYERS
    label.Adornee = player.Character and (player.Character:FindFirstChild("HumanoidRootPart") or player.Character:FindFirstChildWhichIsA("BasePart"))
    label.Parent = ScreenGui

    local text = Instance.new("TextLabel")
    text.Parent = label
    text.BackgroundColor3 = Color3.new(0, 0, 0)
    text.BackgroundTransparency = 0.45
    text.Size = UDim2.new(1, 0, 1, 0)
    text.Font = Enum.Font.GothamBold
    text.Text = player.DisplayName
    text.TextColor3 = COR_ESP
    text.TextScaled = true
    text.TextStrokeTransparency = 1

    local bgCorner = Instance.new("UICorner")
    bgCorner.CornerRadius = UDim.new(0, 6)
    bgCorner.Parent = text

    local obj = {highlight = highlight, label = label}

    obj.conn = player.CharacterAdded:Connect(function(c)
        task.wait(0.5)
        if espEnabled and espObjects[player] == obj then
            highlight.Adornee = c
            highlight.Parent = workspace.CurrentCamera
            local r = c:FindFirstChild("HumanoidRootPart") or c:FindFirstChildWhichIsA("BasePart")
            if r then label.Adornee = r end
        end
    end)

    local cam = workspace.CurrentCamera
    obj.rconn = RunService.RenderStepped:Connect(function()
        if not espEnabled or espObjects[player] ~= obj then return end
        local c = player.Character
        local r = c and c:FindFirstChild("HumanoidRootPart")
        local hum = c and c:FindFirstChild("Humanoid")

        if c and (not highlight.Parent or highlight.Adornee ~= c) then
            highlight.Adornee = c
            if not highlight.Parent then highlight.Parent = workspace.CurrentCamera end
        end
        if r and label.Adornee ~= r then
            label.Adornee = r
        end

        if not r or not hum or hum.Health <= 0 then
            label.Enabled = false
            return
        end

        local dist = (r.Position - cam.CFrame.Position).Magnitude
        if dist > DIST_PLAYERS then
            label.Enabled = false
            return
        end

        label.Enabled = true
        text.Text = player.DisplayName .. " [" .. math.floor(dist) .. "m]"
    end)

    espObjects[player] = obj
end

local function refreshESP()
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and not espObjects[p] then
            createESP(p)
        end
    end
end

-- ============================================================
-- ⚡⚡ ESP DE NPC — VERSÃO OTIMIZADA v2 ⚡⚡
-- Fixes: scan 4x mais rápido (1s) + chunks 4x maiores (2000),
-- DescendantAdded pra NPCs novos instantâneos, contador cacheado.
-- ============================================================
local npcEspEnabled = false
local npcTracked = {}      -- [model] = {highlight, label, text}
local npcCandidates = {}   -- fila de modelos aguardando ESP
local npcCount = 0         -- ✅ contador cacheado (não usa pairs no loop)
local npcScanIndex = 0
local npcDescendantsCache = nil
local npcLoopConn = nil
local npcAddedConn = nil

local function removeNpcEsp(model)
    local obj = npcTracked[model]
    if obj then
        if obj.highlight then obj.highlight:Destroy() end
        if obj.label then obj.label:Destroy() end
        npcTracked[model] = nil
        npcCount = npcCount - 1
    end
end

local function clearNpcEsp()
    for model in pairs(npcTracked) do
        local obj = npcTracked[model]
        if obj.highlight then obj.highlight:Destroy() end
        if obj.label then obj.label:Destroy() end
    end
    npcTracked = {}
    npcCandidates = {}
    npcCount = 0
    npcScanIndex = 0
    npcDescendantsCache = nil
end

local function makeNpcVisual(model, root, name)
    local highlight = Instance.new("Highlight")
    highlight.Name = "ESP_NPC"
    highlight.FillColor = Color3.fromRGB(255, 170, 0)
    highlight.OutlineColor = Color3.fromRGB(255, 170, 0)
    highlight.FillTransparency = 1
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Adornee = model
    highlight.Parent = workspace.CurrentCamera

    local label = Instance.new("BillboardGui")
    label.AlwaysOnTop = true
    label.Size = UDim2.new(0, 150, 0, 22)
    label.StudsOffset = Vector3.new(0, 3.5, 0)
    label.MaxDistance = DIST_NPCS
    label.Adornee = root
    label.Enabled = false
    label.Parent = ScreenGui

    local text = Instance.new("TextLabel")
    text.Parent = label
    text.BackgroundColor3 = Color3.new(0, 0, 0)
    text.BackgroundTransparency = 0.45
    text.Size = UDim2.new(1, 0, 1, 0)
    text.Font = Enum.Font.GothamBold
    text.Text = name
    text.TextColor3 = Color3.fromRGB(255, 170, 0)
    text.TextScaled = true
    local bgC = Instance.new("UICorner")
    bgC.CornerRadius = UDim.new(0, 6)
    bgC.Parent = text

    npcTracked[model] = {highlight = highlight, label = label, text = text}
    npcCount = npcCount + 1
end

local function isNpcCandidate(model)
    if npcTracked[model] then return false end
    if Players:GetPlayerFromCharacter(model) then return false end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    if not model:FindFirstChild("HumanoidRootPart") and not model:FindFirstChildWhichIsA("BasePart") then return false end
    return true
end

-- ✅ Scan incremental: pega os descendants UMA VEZ e vai consumindo aos poucos.
-- Quando termina, re-escaneia do início (pega NPCs que mudaram).
local function incrementalScan()
    if not npcDescendantsCache or npcScanIndex >= #npcDescendantsCache then
        npcDescendantsCache = workspace:GetDescendants()
        npcScanIndex = 0
    end

    local list = npcDescendantsCache
    local total = #list
    local limit = math.min(npcScanIndex + NPC_SCAN_CHUNK, total)
    for i = npcScanIndex + 1, limit do
        local model = list[i]
        if model and model.Parent and model:IsA("Model") and isNpcCandidate(model) then
            table.insert(npcCandidates, model)
        end
    end
    npcScanIndex = limit
end

-- ✅ NPCs que surgem DEPOIS (spawn) entram na fila na hora, sem esperar o scan
local function onDescendantAdded(inst)
    if not npcEspEnabled then return end
    if inst:IsA("Model") then
        task.delay(0.3, function() -- espera o character montar
            if npcEspEnabled and inst.Parent and isNpcCandidate(inst) then
                table.insert(npcCandidates, inst)
            end
        end)
    end
end

-- ⚡ LOOP CENTRAL ÚNICO
local function startNpcLoop()
    local cam = workspace.CurrentCamera
    local lastLabelUpdate = 0
    local lastScan = 0

    npcLoopConn = RunService.Heartbeat:Connect(function()
        if not npcEspEnabled then return end
        local now = os.clock()

        -- 1) SCAN (a cada 1s, 2000 objetos por vez)
        if now - lastScan >= NPC_SCAN_INTERVAL then
            lastScan = now
            incrementalScan()
        end

        -- 2) PROMOVE candidatos → ESP (até 10 por frame, respeitando NPC_MAX)
        local promoted = 0
        while promoted < 10 and #npcCandidates > 0 and npcEspEnabled do
            if npcCount >= NPC_MAX then break end
            local model = table.remove(npcCandidates)
            if model and model.Parent and isNpcCandidate(model) then
                local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
                if root then
                    makeNpcVisual(model, root, model.Name)
                    promoted = promoted + 1
                end
            end
        end

        -- 3) ATUALIZA LABELS a cada NPC_UPDATE_LABEL segundos
        if now - lastLabelUpdate >= NPC_UPDATE_LABEL then
            lastLabelUpdate = now
            local camPos = cam.CFrame.Position
            for model, obj in pairs(npcTracked) do
                if not model.Parent then
                    removeNpcEsp(model)
                else
                    local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
                    if root then
                        obj.label.Adornee = root
                        local dist = (root.Position - camPos).Magnitude
                        if dist <= DIST_NPCS then
                            obj.label.Enabled = true
                            obj.text.Text = model.Name .. " [" .. math.floor(dist) .. "m]"
                            if not obj.highlight.Enabled then obj.highlight.Enabled = true end
                        else
                            obj.label.Enabled = false
                            if obj.highlight.Enabled then obj.highlight.Enabled = false end
                        end
                    else
                        obj.label.Enabled = false
                    end
                end
            end
        end
    end)

    npcAddedConn = workspace.DescendantAdded:Connect(onDescendantAdded)
end

local function setNpcEsp(on)
    npcEspEnabled = on
    if on then
        clearNpcEsp()
        startNpcLoop()
        notify("ESP NPC", "Ativado (otimizado)")
    else
        if npcLoopConn then npcLoopConn:Disconnect() npcLoopConn = nil end
        if npcAddedConn then npcAddedConn:Disconnect() npcAddedConn = nil end
        clearNpcEsp()
        notify("ESP NPC", "Desativado")
    end
end

-- ============================================================
-- FLY (liga/desliga pelo atalho configurável + trava ao digitar)
-- ============================================================
local flyEnabled = false
local flySpeed = 50
local flyConn, flyBG, flyBV = nil, nil, nil
local setFlyToggle = nil -- controle do toggle do menu (preenchido na seção do menu)

-- ✅ Detecta QUALQUER TextBox focada (chat, busca, etc.)
local function isTyping()
    return UserInputService:GetFocusedTextBox() ~= nil
end

local function destroyFly()
    if flyConn then flyConn:Disconnect() flyConn = nil end
    local root = GetRoot()
    if root then
        for _, v in pairs(root:GetChildren()) do
            if v:IsA("BodyGyro") or v:IsA("BodyVelocity") then v:Destroy() end
        end
    end
    flyBG, flyBV = nil, nil
end

-- retorna true se o fly ficou ligado
local function setFly(on)
    destroyFly()
    flyEnabled = false

    if on then
        local root = GetRoot()
        if not root then return false end
        flyEnabled = true

        flyBG = Instance.new("BodyGyro")
        flyBG.P = 9e4
        flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
        flyBG.CFrame = root.CFrame
        flyBG.Parent = root

        flyBV = Instance.new("BodyVelocity")
        flyBV.Velocity = Vector3.new(0, 0, 0)
        flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        flyBV.Parent = root

        local bg, bv = flyBG, flyBV
        flyConn = RunService.Heartbeat:Connect(function()
            if not flyEnabled then return end
            if not bv.Parent or not bg.Parent then return end

            -- 🔒 TRAVA: digitando em qualquer TextBox (chat etc.) = não se move
            if isTyping() then
                bv.Velocity = Vector3.new(0, 0, 0)
                return
            end

            local cam = workspace.CurrentCamera
            local dir = Vector3.new(0, 0, 0)
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir = dir - Vector3.new(0, 1, 0) end
            bv.Velocity = dir * flySpeed
            bg.CFrame = cam.CFrame
        end)
    end

    return flyEnabled
end

-- ============================================================
-- LOOP ESP PLAYERS
-- ============================================================
task.spawn(function()
    while true do
        task.wait(2)
        if espEnabled then
            refreshESP()
            for p, obj in pairs(espObjects) do
                if not obj.highlight or not obj.highlight.Parent then
                    createESP(p)
                elseif p.Character and obj.highlight.Adornee ~= p.Character then
                    obj.highlight.Adornee = p.Character
                end
            end
        end
    end
end)

Players.PlayerAdded:Connect(function(player)
    if espEnabled then
        task.wait(0.5)
        createESP(player)
    end
end)

Players.PlayerRemoving:Connect(function(player)
    cleanupPlayer(player)
end)

-- ============================================================
-- CONTEÚDO DO MENU
-- ============================================================

-- ---------- BARRA DE ABAS (dentro do Mini Hub) ----------
local TabBar = Instance.new("Frame")
TabBar.Parent = MainFrame
TabBar.BackgroundTransparency = 1
TabBar.Position = UDim2.new(0, 8, 0, 46)
TabBar.Size = UDim2.new(1, -16, 0, 28)

local tabLayout = Instance.new("UIListLayout")
tabLayout.Parent = TabBar
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Padding = UDim.new(0, 6)

local function CreateTabButton(text, order)
    local b = Instance.new("TextButton")
    b.Parent = TabBar
    b.BackgroundColor3 = THEME.card
    b.BorderSizePixel = 0
    b.Size = UDim2.new(0.5, -3, 1, 0)
    b.Font = Enum.Font.GothamBold
    b.Text = text
    b.TextColor3 = THEME.textDim
    b.TextSize = 12
    b.AutoButtonColor = false
    b.LayoutOrder = order
    Corner(b, 8)
    Stroke(b, THEME.border, 1)
    return b
end

local TabMainBtn = CreateTabButton("⚙ Principal", 1)
local TabPlayersBtn = CreateTabButton("👥 Jogadores", 2)

-- ---------- ABA PRINCIPAL ----------
local Page = Instance.new("Frame")
Page.Parent = MainFrame
Page.BackgroundTransparency = 1
Page.Position = UDim2.new(0, 0, 0, 82)
Page.Size = UDim2.new(1, 0, 0, 0)
Page.AutomaticSize = Enum.AutomaticSize.Y

local padding = Instance.new("UIPadding")
padding.Parent = Page
padding.PaddingLeft = UDim.new(0, 8)
padding.PaddingRight = UDim.new(0, 8)
padding.PaddingTop = UDim.new(0, 0)
padding.PaddingBottom = UDim.new(0, 14)

local list = Instance.new("UIListLayout")
list.Parent = Page
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 6)

list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    Page.Size = UDim2.new(1, 0, 0, list.AbsoluteContentSize.Y)
end)

-- VISUAL
CreateToggle(Page, "ESP Jogadores (Verde)", function(on)
    espEnabled = on
    if on then
        refreshESP()
        notify("ESP", "Ativado")
    else
        for p, _ in pairs(espObjects) do cleanupPlayer(p) end
        notify("ESP", "Desativado")
    end
end)

CreateSlider(Page, "Distância Jogadores", 50, 2000, 900, function(v) DIST_PLAYERS = v end)

CreateToggle(Page, "🤖 ESP NPCs (Laranja)", setNpcEsp)

CreateSlider(Page, "Distância NPCs", 50, 2000, 900, function(v) DIST_NPCS = v end)

-- MOVIMENTO
local _, flyToggleSetter = CreateToggle(Page, "Fly (WASD + Espaço/Shift)", function(on)
    if on then
        if not setFly(true) then
            notify("Fly", "Sem personagem!")
            task.defer(function() setFlyToggle(false) end) -- volta o toggle pra OFF
            return
        end
        notify("Fly", "Ativado")
    else
        setFly(false)
        notify("Fly", "Desativado")
    end
end)
setFlyToggle = flyToggleSetter

CreateSlider(Page, "Velocidade Fly", 10, 200, 50, function(v) flySpeed = v end)

-- ⌨ Tecla do Fly (configurável)
CreateKeybind(Page, "Tecla do Fly", flyKey, function(newKey)
    flyKey = newKey
end)

-- ⌨ ATALHO: a mesma tecla liga E desliga (ignora se estiver digitando ou escolhendo tecla)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed or listeningKey then return end
    if input.KeyCode == flyKey and not isTyping() then
        setFlyToggle(not flyEnabled)
    end
end)

-- ---------- ABA JOGADORES (ver câmera do jogador) ----------
local PlayersPage = Instance.new("Frame")
PlayersPage.BackgroundTransparency = 1
PlayersPage.Position = UDim2.new(0, 0, 0, 82)
PlayersPage.Size = UDim2.new(1, 0, 0, 258)
-- (o Parent é definido pelo showTab; só fica ligada à janela quando a aba está aberta)

local ppStatus = Instance.new("TextLabel")
ppStatus.Parent = PlayersPage
ppStatus.BackgroundTransparency = 1
ppStatus.Position = UDim2.new(0, 12, 0, 0)
ppStatus.Size = UDim2.new(1, -24, 0, 18)
ppStatus.Font = Enum.Font.Gotham
ppStatus.Text = "Câmera: normal"
ppStatus.TextColor3 = THEME.textDim
ppStatus.TextSize = 12
ppStatus.TextXAlignment = Enum.TextXAlignment.Left

-- 🔍 Pesquisa de jogadores (filtra por DisplayName ou Name)
local SearchBox = Instance.new("TextBox")
SearchBox.Parent = PlayersPage
SearchBox.BackgroundColor3 = THEME.card
SearchBox.BorderSizePixel = 0
SearchBox.Position = UDim2.new(0, 8, 0, 22)
SearchBox.Size = UDim2.new(1, -16, 0, 28)
SearchBox.Font = Enum.Font.Gotham
SearchBox.Text = ""
SearchBox.PlaceholderText = "🔍 Pesquisar jogador..."
SearchBox.PlaceholderColor3 = THEME.textDim
SearchBox.TextColor3 = THEME.text
SearchBox.TextSize = 12
SearchBox.TextXAlignment = Enum.TextXAlignment.Left
SearchBox.ClearTextOnFocus = false
Corner(SearchBox, 8)
local sbStroke = Stroke(SearchBox, THEME.border, 1)
SearchBox.Focused:Connect(function() sbStroke.Color = THEME.accent end)
SearchBox.FocusLost:Connect(function() sbStroke.Color = THEME.border end)

local sbPadding = Instance.new("UIPadding")
sbPadding.Parent = SearchBox
sbPadding.PaddingLeft = UDim.new(0, 10)
sbPadding.PaddingRight = UDim.new(0, 10)

local PlayerList = Instance.new("ScrollingFrame")
PlayerList.Parent = PlayersPage
PlayerList.BackgroundTransparency = 1
PlayerList.BorderSizePixel = 0
PlayerList.Position = UDim2.new(0, 8, 0, 56)
PlayerList.Size = UDim2.new(1, -16, 0, 194)
PlayerList.CanvasSize = UDim2.new(0, 0, 0, 0)
PlayerList.AutomaticCanvasSize = Enum.AutomaticSize.Y
PlayerList.ScrollBarThickness = 3
PlayerList.ScrollBarImageColor3 = THEME.accentDim

local plLayout = Instance.new("UIListLayout")
plLayout.Parent = PlayerList
plLayout.SortOrder = Enum.SortOrder.LayoutOrder
plLayout.Padding = UDim.new(0, 5)
plLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

-- espaço simétrico: linhas centralizadas, contorno/botões não cortam na borda e a barra de rolagem fica na folga da direita
local plPadding = Instance.new("UIPadding")
plPadding.Parent = PlayerList
plPadding.PaddingLeft = UDim.new(0, 6)
plPadding.PaddingRight = UDim.new(0, 6)
plPadding.PaddingTop = UDim.new(0, 3)
plPadding.PaddingBottom = UDim.new(0, 3)

-- 📏 A aba Jogadores acompanha a altura da aba Principal:
-- a janela não fica com espaço vazio embaixo e a lista usa todo o espaço disponível
-- A janela agora ajusta a altura para CADA aba (sem espaço vazio embaixo):
--  • Principal: altura do conteúdo dela
--  • Jogadores: altura da lista (até o máximo = altura da aba Principal; passou disso, rola)
local currentTab = "main"

local function applyHeight()
    local h
    if currentTab == "main" then
        h = 82 + list.AbsoluteContentSize.Y + 14
    else
        h = 82 + PlayersPage.Size.Y.Offset
    end
    MainFrame.AutomaticSize = Enum.AutomaticSize.None
    MainFrame.Size = UDim2.new(MainFrame.Size.X.Scale, MainFrame.Size.X.Offset, 0, h)
end

local function syncPlayersHeight()
    local mainH = list.AbsoluteContentSize.Y + 14
    if mainH < 150 then return end
    local maxListH = mainH - 64
    local listH = math.clamp(plLayout.AbsoluteContentSize.Y + 6, 40, maxListH)
    PlayerList.Size = UDim2.new(1, -16, 0, listH)
    PlayersPage.Size = UDim2.new(1, 0, 0, 56 + listH + 8)
    applyHeight()
end
list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncPlayersHeight)
plLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncPlayersHeight)
syncPlayersHeight()

local refreshPlayerList -- declarada antes (start/stop usam)
local spectateConn = nil

local function stopSpectate()
    spectatingPlayer = nil
    if spectateConn then spectateConn:Disconnect() spectateConn = nil end
    local cam = workspace.CurrentCamera
    local c = GetChar()
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if hum then cam.CameraSubject = hum end
    cam.CameraType = Enum.CameraType.Custom
    refreshPlayerList()
end

local function startSpectate(p)
    local c = p.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if not hum then
        notify("Câmera", p.DisplayName .. " está sem personagem")
        return
    end
    spectatingPlayer = p
    if spectateConn then spectateConn:Disconnect() end
    -- mantém a câmera no alvo mesmo se ele respawnar
    spectateConn = RunService.RenderStepped:Connect(function()
        local cam = workspace.CurrentCamera
        local tc = p.Character
        local th = tc and tc:FindFirstChildOfClass("Humanoid")
        if th and cam.CameraSubject ~= th then
            cam.CameraSubject = th
        end
    end)
    workspace.CurrentCamera.CameraSubject = hum
    refreshPlayerList()
    notify("Câmera", "Vendo " .. p.DisplayName)
end

refreshPlayerList = function()
    for _, child in ipairs(PlayerList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end

    local query = SearchBox.Text:lower()
    local others = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            if query == ""
            or p.DisplayName:lower():find(query, 1, true)
            or p.Name:lower():find(query, 1, true) then
                table.insert(others, p)
            end
        end
    end
    table.sort(others, function(a, b) return a.DisplayName:lower() < b.DisplayName:lower() end)

    for i, p in ipairs(others) do
        local row = Instance.new("Frame")
        row.Parent = PlayerList
        row.BackgroundColor3 = THEME.card
        row.BorderSizePixel = 0
        row.Size = UDim2.new(1, 0, 0, 32)
        row.LayoutOrder = i
        Corner(row, 8)
        Stroke(row, THEME.border, 1)

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Parent = row
        nameLbl.BackgroundTransparency = 1
        nameLbl.Position = UDim2.new(0, 10, 0, 0)
        nameLbl.Size = UDim2.new(1, -82, 1, 0)
        nameLbl.Font = Enum.Font.Gotham
        nameLbl.Text = p.DisplayName
        nameLbl.TextColor3 = (spectatingPlayer == p) and THEME.accent or THEME.text
        nameLbl.TextSize = 12
        nameLbl.TextXAlignment = Enum.TextXAlignment.Left
        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

        local viewBtn = Instance.new("TextButton")
        viewBtn.Parent = row
        viewBtn.BackgroundColor3 = (spectatingPlayer == p) and THEME.redDark or THEME.green
        viewBtn.BackgroundTransparency = 0
        viewBtn.BorderSizePixel = 0
        viewBtn.AnchorPoint = Vector2.new(1, 0.5)
        viewBtn.Position = UDim2.new(1, -6, 0.5, 0)
        viewBtn.Size = UDim2.new(0, 64, 0, 22)
        viewBtn.Font = Enum.Font.GothamBold
        viewBtn.Text = (spectatingPlayer == p) and "⏹ Parar" or "👁 Ver"
        viewBtn.TextColor3 = Color3.new(1, 1, 1)
        viewBtn.TextSize = 11
        Corner(viewBtn, 6)
        Stroke(viewBtn, (spectatingPlayer == p) and THEME.redLight or THEME.greenLight, 1)

        viewBtn.MouseButton1Click:Connect(function()
            if spectatingPlayer == p then
                stopSpectate()
            else
                startSpectate(p)
            end
        end)
    end

    ppStatus.Text = spectatingPlayer and ("Vendo: " .. spectatingPlayer.DisplayName) or "Câmera: normal"
    ppStatus.TextColor3 = spectatingPlayer and THEME.accent or THEME.textDim
end

SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    refreshPlayerList()
end)

Players.PlayerAdded:Connect(function()
    task.defer(refreshPlayerList)
end)
Players.PlayerRemoving:Connect(function(p)
    if spectatingPlayer == p then stopSpectate() end
    task.defer(refreshPlayerList) -- defer: no PlayerRemoving o jogador ainda está na lista
end)
refreshPlayerList()

-- ---------- TROCA DE ABAS ----------
local function showTab(name)
    local isMain = (name == "main")
    currentTab = name
    Page.Parent = isMain and MainFrame or nil
    PlayersPage.Parent = (not isMain) and MainFrame or nil

    local function styleTab(btn, active)
        btn.BackgroundColor3 = active and THEME.accentDim or THEME.card
        btn.TextColor3 = active and THEME.text or THEME.textDim
        local st = btn:FindFirstChildOfClass("UIStroke")
        if st then st.Color = active and THEME.accent or THEME.border end
    end
    styleTab(TabMainBtn, isMain)
    styleTab(TabPlayersBtn, not isMain)
    applyHeight()
end

TabMainBtn.MouseButton1Click:Connect(function() showTab("main") end)
TabPlayersBtn.MouseButton1Click:Connect(function()
    refreshPlayerList()
    showTab("players")
end)
showTab("main")

-- Fechar
CloseBtn.MouseButton1Click:Connect(function()
    espEnabled = false
    for p, _ in pairs(espObjects) do cleanupPlayer(p) end
    if npcEspEnabled then
        setNpcEsp(false)
    end
    if spectatingPlayer then stopSpectate() end
    setFly(false)
    ScreenGui:Destroy()
end)

print("⚡ MINI HUB carregado! (ESP Players, ESP NPCs otimizado v2, Fly com tecla configurável + trava ao digitar, aba Jogadores)")
