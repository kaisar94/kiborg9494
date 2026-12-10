-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar AntiAFK — VirtualUser + input simulation + camera rotation
-- Не кикает за бездействие. Работает в играх с обычным 20-мин AFK-киком.

print("[Kaisar AntiAFK] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local VIM_SERVICE = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local VU_SERVICE = pcall(function() return game:GetService("VirtualUser") end) and game:GetService("VirtualUser") or nil
local WS = workspace
local LP = Players.LocalPlayer

-- ═════════ НАСТРОЙКИ ═════════
local CFG = {
    Interval = 60,            -- сек между полными циклами анти-афк
    MicroInterval = 8,        -- сек между микро-действиями
    UseJump = false,          -- прыгать (может ломать сценарий)
    UseCamera = true,         -- двигать камеру
    UseCharacterRotate = false, -- поворачивать персонажа (видно другим игрокам!)
    UseVU = true,             -- VirtualUser:CaptureController
    UseVIM = true,            -- VirtualInputManager key events
    Verbose = true,           -- логировать каждое действие
}

local stats = {
    startTime = tick(),
    cycles = 0,
    actions = 0,
    lastActionAt = 0,
}

local function log(msg, color)
    if not CFG.Verbose then return end
    print(("[Kaisar AntiAFK] "..tostring(msg)))
end

local function getHum()
    local c = LP.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function getCam()
    return WS.CurrentCamera
end

-- ═════════ ДЕЙСТВИЯ ═════════
local actions = {}

-- 1. VirtualUser:CaptureController — самый надёжный способ для AFK
actions.vu_capture = function()
    if not CFG.UseVU or not VU_SERVICE then return false end
    local ok2 = pcall(function()
        VU_SERVICE:CaptureController()
        VU_SERVICE:ClickButton2(Vector2.new(0, 0))
    end)
    return ok2
end

-- 2. VIM: нажать WASD коротко
actions.vim_wasd = function()
    if not CFG.UseVIM or not VIM_SERVICE then return false end
    local key = Enum.KeyCode[({"W","A","S","D"})[math.random(1, 4)]]
    local ok2 = pcall(function()
        VIM_SERVICE:SendKeyEvent(true, key, false, game)
    end)
    task.wait(0.05)
    pcall(function()
        VIM_SERVICE:SendKeyEvent(false, key, false, game)
    end)
    return ok2
end

-- 3. VIM: нажать Space
actions.vim_space = function()
    if not CFG.UseVIM or not VIM_SERVICE then return false end
    pcall(function() VIM_SERVICE:SendKeyEvent(true, Enum.KeyCode.Space, false, game) end)
    task.wait(0.05)
    pcall(function() VIM_SERVICE:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
    return true
end

-- 4. Движение камеры
actions.camera_rotate = function()
    if not CFG.UseCamera then return false end
    local cam = getCam()
    if not cam then return false end
    local ok2 = pcall(function()
        local orig = cam.CFrame
        local angle = math.rad(math.random(-15, 15))
        local newCF = orig * CFrame.Angles(0, angle, 0)
        cam.CFrame = newCF
        task.wait(0.15)
        cam.CFrame = orig
    end)
    return ok2
end

-- 5. Character поворот (видно со стороны)
actions.char_rotate = function()
    if not CFG.UseCharacterRotate then return false end
    local root = getRoot()
    if not root then return false end
    local ok2 = pcall(function()
        local origCF = root.CFrame
        root.CFrame = origCF * CFrame.Angles(0, math.rad(math.random(-45, 45)), 0)
        task.wait(0.1)
        root.CFrame = origCF
    end)
    return ok2
end

-- 6. Humanoid Jump
actions.jump = function()
    if not CFG.UseJump then return false end
    local h = getHum()
    if not h then return false end
    pcall(function() h.Jump = true end)
    return true
end

-- 7. UIS: имитация движения мыши (для игр с mouse-position-AFK детекторами)
actions.mouse_move = function()
    if not VIM_SERVICE then return false end
    local ok2 = pcall(function()
        local pos = UIS:GetMouseLocation()
        VIM_SERVICE:SendMouseMoveEvent(pos.X + math.random(-30, 30), pos.Y + math.random(-30, 30), game)
    end)
    return ok2
end

-- 8. Toggle walk speed микро-импульс
actions.speed_impulse = function()
    local h = getHum()
    if not h then return false end
    local orig = h.WalkSpeed
    pcall(function() h.WalkSpeed = orig + 0.5 end)
    task.wait(0.05)
    pcall(function() h.WalkSpeed = orig end)
    return true
end

-- ═════════ ОЧЕРЕДЬ ДЕЙСТВИЙ ═════════
local actionQueue = {
    "vu_capture",
    "mouse_move",
    "vim_wasd",
    "camera_rotate",
    "vu_capture",
    "vim_space",
    "speed_impulse",
    "camera_rotate",
    "char_rotate",
    "vu_capture",
    "vim_wasd",
    "mouse_move",
}

local qIndex = 1

local function runOneAction()
    local name = actionQueue[qIndex]
    qIndex = qIndex + 1
    if qIndex > #actionQueue then qIndex = 1 end

    local fn = actions[name]
    if not fn then return false end

    local ok2 = fn()
    if ok2 then
        stats.actions = stats.actions + 1
        stats.lastActionAt = tick()
        log(("✓ %s (всего: %d)"):format(name, stats.actions))
    end
    return ok2
end

-- ═════════ ГЛАВНЫЙ ЦИКЛ ═════════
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
        log(("── цикл #%d | работает %d мин | действий: %d"):format(stats.cycles, mins, stats.actions), nil)
    end
end)

-- ═════════ Character respawn — сброс состояния ═════════
LP.CharacterAdded:Connect(function()
    task.wait(1)
    log("Character respawn — анти-афк продолжает")
end)

-- ═════════ СТОП по внешнему сигналу ═════════
_G.KaisarAntiAFKStop = function()
    pcall(task.cancel, microThread)
    pcall(task.cancel, cycleThread)
    print("[Kaisar AntiAFK] ОСТАНОВЛЕН")
end

-- ═════════ БЫСТРЫЙ СТАРТ ═════════
task.wait(0.5)
runOneAction()  -- сразу одно действие чтобы не ждать

log("════════════════════════════════════════════", nil)
log("Kaisar AntiAFK АКТИВЕН", nil)
log(("Интервал микро: %ds"):format(CFG.MicroInterval), nil)
log(("Интервал цикла: %ds"):format(CFG.Interval), nil)
log("VU: "..(CFG.UseVU and "ON" or "OFF").." | VIM: "..(CFG.UseVIM and "ON" or "OFF").." | Cam: "..(CFG.UseCamera and "ON" or "OFF"), nil)
log("Остановить: _G.KaisarAntiAFKStop()", nil)
log("════════════════════════════════════════════", nil)

end)

if ok then
    print("[Kaisar AntiAFK] ✓ OK")
else
    warn("[Kaisar AntiAFK] FATAL: " .. tostring(err))
    if debug and debug.traceback then warn(debug.traceback()) end
end
