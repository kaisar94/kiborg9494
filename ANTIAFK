-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar AntiAFK + UI — VirtualUser + input simulation + visual badge

print("[Kaisar AntiAFK] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenSvc = game:GetService("TweenService")
local VIM_SERVICE = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local VU_SERVICE = pcall(function() return game:GetService("VirtualUser") end) and game:GetService("VirtualUser") or nil
local WS = workspace
local LP = Players.LocalPlayer

-- ═════════ НАСТРОЙКИ ═════════
local CFG = {
    Interval = 60,
    MicroInterval = 8,
    UseJump = false,
    UseCamera = true,
    UseCharacterRotate = false,
    UseVU = true,
    UseVIM = true,
    Verbose = true,
}

local stats = {
    startTime = tick(),
    cycles = 0,
    actions = 0,
    lastActionAt = 0,
    lastActionName = "—",
    running = true,
}

local function log(msg, color)
    if not CFG.Verbose then return end
    print(("[Kaisar AntiAFK] "..tostring(msg)))
end

local function getHum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getCam() return WS.CurrentCamera end

-- ═════════ ДЕЙСТВИЯ ═════════
local actions = {}

actions.vu_capture = function()
    if not CFG.UseVU or not VU_SERVICE then return false end
    return pcall(function()
        VU_SERVICE:CaptureController()
        VU_SERVICE:ClickButton2(Vector2.new(0, 0))
    end)
end

actions.vim_wasd = function()
    if not CFG.UseVIM or not VIM_SERVICE then return false end
    local key = Enum.KeyCode[({"W","A","S","D"})[math.random(1, 4)]]
    local ok2 = pcall(function() VIM_SERVICE:SendKeyEvent(true, key, false, game) end)
    task.wait(0.05)
    pcall(function() VIM_SERVICE:SendKeyEvent(false, key, false, game) end)
    return ok2
end

actions.vim_space = function()
    if not CFG.UseVIM or not VIM_SERVICE then return false end
    pcall(function() VIM_SERVICE:SendKeyEvent(true, Enum.KeyCode.Space, false, game) end)
    task.wait(0.05)
    pcall(function() VIM_SERVICE:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
    return true
end

actions.camera_rotate = function()
    if not CFG.UseCamera then return false end
    local cam = getCam(); if not cam then return false end
    return pcall(function()
        local orig = cam.CFrame
        cam.CFrame = orig * CFrame.Angles(0, math.rad(math.random(-15, 15)), 0)
        task.wait(0.15)
        cam.CFrame = orig
    end)
end

actions.char_rotate = function()
    if not CFG.UseCharacterRotate then return false end
    local root = getRoot(); if not root then return false end
    return pcall(function()
        local origCF = root.CFrame
        root.CFrame = origCF * CFrame.Angles(0, math.rad(math.random(-45, 45)), 0)
        task.wait(0.1)
        root.CFrame = origCF
    end)
end

actions.jump = function()
    if not CFG.UseJump then return false end
    local h = getHum(); if not h then return false end
    pcall(function() h.Jump = true end)
    return true
end

actions.mouse_move = function()
    if not VIM_SERVICE then return false end
    return pcall(function()
        local pos = UIS:GetMouseLocation()
        VIM_SERVICE:SendMouseMoveEvent(pos.X + math.random(-30, 30), pos.Y + math.random(-30, 30), game)
    end)
end

actions.speed_impulse = function()
    local h = getHum(); if not h then return false end
    local orig = h.WalkSpeed
    pcall(function() h.WalkSpeed = orig + 0.5 end)
    task.wait(0.05)
    pcall(function() h.WalkSpeed = orig end)
    return true
end

local actionQueue = {
    "vu_capture","mouse_move","vim_wasd","camera_rotate",
    "vu_capture","vim_space","speed_impulse","camera_rotate",
    "char_rotate","vu_capture","vim_wasd","mouse_move",
}
local qIndex = 1

local function runOneAction()
    if not stats.running then return false end
    local name = actionQueue[qIndex]
    qIndex = qIndex + 1
    if qIndex > #actionQueue then qIndex = 1 end
    local fn = actions[name]
    if not fn then return false end
    local ok2 = fn()
    if ok2 then
        stats.actions = stats.actions + 1
        stats.lastActionAt = tick()
        stats.lastActionName = name
        log(("✓ %s (всего: %d)"):format(name, stats.actions))
    end
    return ok2
end

-- ═════════ UI ═════════
local C = {
    bg      = Color3.fromRGB(15, 15, 20),
    bg2     = Color3.fromRGB(24, 24, 32),
    green   = Color3.fromRGB(34, 197, 94),
    red     = Color3.fromRGB(239, 68, 68),
    gold    = Color3.fromRGB(250, 204, 21),
    cyan    = Color3.fromRGB(34, 211, 238),
    dim     = Color3.fromRGB(120, 120, 140),
    text    = Color3.fromRGB(240, 240, 248),
    border  = Color3.fromRGB(50, 50, 68),
}

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = parent; return o
end
local function round(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c end
local function stroke(o, col, th, tr)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1
    s.Transparency = tr or 0; s.Parent = o; return s
end
local function pad(o, p)
    local pd = Instance.new("UIPadding")
    pd.PaddingLeft = UDim.new(0, p); pd.PaddingRight = UDim.new(0, p)
    pd.PaddingTop = UDim.new(0, p); pd.PaddingBottom = UDim.new(0, p); pd.Parent = o
end

local gui = Instance.new("ScreenGui")
gui.Name = "KaisarAntiAFK"; gui.ResetOnSpawn = false; gui.DisplayOrder = 200
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global; gui.Parent = LP:WaitForChild("PlayerGui")
gui.IgnoreGuiInset = true

-- Малый бейдж
local W, H = 220, 68
local badge = mk("Frame", {
    Size = UDim2.new(0, W, 0, H),
    Position = UDim2.new(1, -W - 12, 0, 12),
    BackgroundColor3 = C.bg, BorderSizePixel = 0,
    Active = true, ZIndex = 10,
}, gui)
round(badge, 10); stroke(badge, C.green, 2, 0)

-- акцентная полоска слева
local accentBar = mk("Frame", {
    Size = UDim2.new(0, 3, 1, -16), Position = UDim2.new(0, 6, 0, 8),
    BackgroundColor3 = C.green, BorderSizePixel = 0, ZIndex = 11,
}, badge)
round(accentBar, 2)

-- иконка статуса (пульсирующий кружок)
local dot = mk("Frame", {
    Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0, 18, 0, 12),
    BackgroundColor3 = C.green, BorderSizePixel = 0, ZIndex = 12,
}, badge)
round(dot, 6)

local dotStroke = stroke(dot, C.green, 1, 0.3)

-- заголовок
local title = mk("TextLabel", {
    Size = UDim2.new(1, -80, 0, 16), Position = UDim2.new(0, 38, 0, 10),
    BackgroundTransparency = 1, Text = "AntiAFK · ON",
    TextColor3 = C.green, Font = Enum.Font.GothamBold, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12,
}, badge)

-- строка с действиями
local sub = mk("TextLabel", {
    Size = UDim2.new(1, -80, 0, 12), Position = UDim2.new(0, 38, 0, 26),
    BackgroundTransparency = 1, Text = "ожидание...",
    TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12,
}, badge)

-- строка со временем / счётчиком
local info = mk("TextLabel", {
    Size = UDim2.new(1, -80, 0, 12), Position = UDim2.new(0, 38, 0, 40),
    BackgroundTransparency = 1, Text = "0 действий · 0:00",
    TextColor3 = C.text, Font = Enum.Font.GothamSemibold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12,
}, badge)

-- статус-бар снизу
local progressBg = mk("Frame", {
    Size = UDim2.new(1, -24, 0, 3), Position = UDim2.new(0, 12, 1, -8),
    BackgroundColor3 = C.bg2, BorderSizePixel = 0, ZIndex = 11,
}, badge)
round(progressBg, 2)
local progressFill = mk("Frame", {
    Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green, BorderSizePixel = 0, ZIndex = 12,
}, progressBg)
round(progressFill, 2)

-- кнопка "×" закрыть
local closeBtn = mk("TextButton", {
    Size = UDim2.new(0, 20, 0, 20), Position = UDim2.new(1, -26, 0, 8),
    BackgroundColor3 = C.bg2, BorderSizePixel = 0, Text = "×",
    TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 14,
    AutoButtonColor = false, Active = true, ZIndex = 12,
}, badge)
round(closeBtn, 4); stroke(closeBtn, C.border, 1, 0.4)

-- кнопка пауза/плей (по клику на сам бейдж кроме close)
local toggleBtn = mk("TextButton", {
    Size = UDim2.new(1, -34, 1, 0), Position = UDim2.new(0, 0, 0, 0),
    BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 9,
}, badge)

-- подсказка "клик = пауза"
local hint = mk("TextLabel", {
    Size = UDim2.new(0, 100, 0, 10), Position = UDim2.new(1, -110, 1, -14),
    BackgroundTransparency = 1, Text = "клик = пауза",
    TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 8,
    TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 12,
}, badge)

-- ═════════ ОБНОВЛЕНИЕ UI ═════════
local function fmtTime(s)
    s = math.floor(s)
    local m = math.floor(s / 60)
    local sec = s % 60
    return ("%d:%02d"):format(m, sec)
end

local function updateUI()
    pcall(function()
        if not badge or not badge.Parent then return end
        local uptime = tick() - stats.startTime
        local statusColor = stats.running and C.green or C.red
        local statusText = stats.running and "AntiAFK · ON" or "AntiAFK · PAUSED"

        title.Text = statusText
        title.TextColor3 = statusColor
        dot.BackgroundColor3 = statusColor
        dotStroke.Color = statusColor
        accentBar.BackgroundColor3 = statusColor
        progressFill.BackgroundColor3 = statusColor

        sub.Text = stats.running and ("▸ "..(stats.lastActionName or "—")) or "▸ пауза"
        sub.TextColor3 = stats.running and C.cyan or C.dim

        info.Text = ("%d действий · %s"):format(stats.actions, fmtTime(uptime))
        info.TextColor3 = C.text

        -- прогресс между микро-действиями
        local elapsed = tick() - (stats.lastActionAt > 0 and stats.lastActionAt or stats.startTime)
        local pct = math.min(1, elapsed / CFG.MicroInterval)
        progressFill.Size = UDim2.new(pct, 0, 1, 0)
        hint.Text = stats.running and "клик = пауза" or "клик = продолжить"
    end)
end

task.spawn(function()
    while true do
        task.wait(0.2)
        updateUI()
    end
end)

-- ═════════ ВЗАИМОДЕЙСТВИЕ ═════════
local function setRunning(v)
    stats.running = v
    if v then
        stats.lastActionAt = tick() - CFG.MicroInterval  -- форсировать скорое действие
        log("▶ Продолжено")
    else
        log("⏸ Пауза")
    end
    updateUI()
end

toggleBtn.MouseButton1Click:Connect(function()
    pcall(function() setRunning(not stats.running) end)
end)

closeBtn.MouseEnter:Connect(function()
    pcall(function() closeBtn.BackgroundColor3 = C.red end)
end)
closeBtn.MouseLeave:Connect(function()
    pcall(function() closeBtn.BackgroundColor3 = C.bg2 end)
end)

closeBtn.MouseButton1Click:Connect(function()
    pcall(function()
        stats.running = false
        pcall(task.cancel, microThread)
        pcall(task.cancel, cycleThread)
        gui:Destroy()
        print("[Kaisar AntiAFK] закрыто пользователем")
    end)
end)

-- перетаскивание
do
    local dragging, dragStart, startPos = false, nil, nil
    badge.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = badge.Position
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            badge.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
end

-- пульсация точки когда работает
task.spawn(function()
    while badge and badge.Parent and stats.running do
        pcall(function()
            TweenSvc:Create(dot, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
                {BackgroundTransparency = 0.5}):Play()
            task.wait(0.6)
            if badge and badge.Parent and stats.running then
                TweenSvc:Create(dot, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
                    {BackgroundTransparency = 0}):Play()
            end
        end)
        task.wait(0.6)
    end
end)

-- ═════════ ЦИКЛЫ ═════════
local microThread = task.spawn(function()
    while true do
        task.wait(CFG.MicroInterval)
        pcall(runOneAction)
    end
end)

local cycleThread = task.spawn(function()
    while true do
        task.wait(CFG.Interval)
        stats.cycles = stats.cycles + 1
        local mins = math.floor((tick() - stats.startTime) / 60)
        log(("── цикл #%d | работает %d мин | действий: %d"):format(stats.cycles, mins, stats.actions))
    end)
end

-- ═════════ Character respawn ═════════
LP.CharacterAdded:Connect(function()
    task.wait(1)
    log("Character respawn — анти-афк продолжает")
end)

-- ═════════ ОСТАНОВКА ═════════
_G.KaisarAntiAFKStop = function()
    stats.running = false
    pcall(task.cancel, microThread)
    pcall(task.cancel, cycleThread)
    if gui then pcall(function() gui:Destroy() end) end
    print("[Kaisar AntiAFK] ОСТАНОВЛЕН")
end
_G.KaisarAntiAFKToggle = function()
    setRunning(not stats.running)
end

-- ═════════ СТАРТ ═════════
task.wait(0.3)
runOneAction()
updateUI()

log("════════════════════════════════════════════")
log("Kaisar AntiAFK АКТИВЕН")
log(("Интервал микро: %ds · цикл: %ds"):format(CFG.MicroInterval, CFG.Interval))
log("Остановить: _G.KaisarAntiAFKStop() · Toggle: _G.KaisarAntiAFKToggle()")
log("════════════════════════════════════════════")

end)

if ok then
    print("[Kaisar AntiAFK] ✓ OK")
else
    warn("[Kaisar AntiAFK] FATAL: " .. tostring(err))
    if debug and debug.traceback then warn(debug.traceback()) end
end
