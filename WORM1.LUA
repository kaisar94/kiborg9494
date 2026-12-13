-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar WormClicker v2 — dig/hit/pickup спам на позиции червя

print("[Kaisar WormClicker v2] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local SoundSvc = game:GetService("SoundService")
local VU = nil; do local o,s = pcall(function() return game:GetService("VirtualUser") end); if o and s then VU = s end end
local VIM = nil; do local o,s = pcall(function() return game:GetService("VirtualInputManager") end); if o and s then VIM = s end end
local vu_ok = false
if VU then vu_ok = pcall(function() VU:CaptureController() end) end
local vim_ok = false
if VIM then vim_ok = pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.A, false, game) end) end

local LP = Players.LocalPlayer
local WS = workspace

local API = {
    fireclickdetector = type(fireclickdetector) == "function",
    fireproximityprompt = type(fireproximityprompt) == "function",
}

local function sound(id)
    pcall(function()
        local s = Instance.new("Sound"); s.SoundId = "rbxassetid://"..id
        s.Volume = 0.2; s.Parent = SoundSvc; s:Play()
        task.delay(2, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967 }

-- ═════════ НАСТРОЙКИ ═════════
local CFG = {
    RunSpeed = 80,
    NormalSpeed = 16,
    KillDistance = 12,
    DigRadius = 20,        -- на каком радиусе искать ClickDetector'ы на земле
    HuntRadius = 3000,
    WormName = "CandyWorm",
    MaxHuntTime = 30,
    ClickInterval = 0.08,
    EInterval = 0.3,       -- как часто жать E (после death)
    HpKeywords = {"hp", "health", "life"},
}

local S = {
    Running = false,
    HuntThread = nil,
    CurrentWorm = nil,
    CurrentPhase = "idle",  -- idle | dig | hit | pickup
    TotalCaught = 0,
    TotalFailed = 0,
    LastCaught = "—",
    StatusText = "idle",
    LogLines = {},
    LastHP = nil,
    StartHP = nil,
}

local function log(msg)
    table.insert(S.LogLines, 1, tostring(msg))
    if #S.LogLines > 25 then table.remove(S.LogLines) end
    print("[WormClicker] "..tostring(msg))
end

local function getChar() return LP.Character end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end
local function getMyPos() local r = getRoot(); return r and r.Position or Vector3.zero end

local function getObjPos(o)
    local ok2, p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        if o:IsA("Model") then
            local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
            return pp and pp.Position
        end
        return nil
    end)
    return ok2 and p or nil
end

local function isWorm(obj)
    if not obj or not obj.Parent then return false end
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    return obj.Name == CFG.WormName
end

local function getWormHP(worm)
    if not worm or not worm.Parent then return nil end
    for _, c in ipairs(worm:GetDescendants()) do
        if c:IsA("NumberValue") or c:IsA("IntValue") then
            local n = string.lower(c.Name)
            for _, kw in ipairs(CFG.HpKeywords) do
                if string.find(n, kw, 1, true) then return c.Value end
            end
        end
    end
    for _, attr in ipairs({"HP", "Health", "Hp", "health", "hp"}) do
        local ok2, v = pcall(function() return worm:GetAttribute(attr) end)
        if ok2 and type(v) == "number" then return v end
    end
    return nil
end

local function findNearestWorm()
    local myPos = getMyPos()
    local best, bestDist = nil, math.huge
    local ok2, desc = pcall(function() return WS:GetDescendants() end)
    if not ok2 or not desc then return nil end
    for _, obj in ipairs(desc) do
        if isWorm(obj) then
            local p = getObjPos(obj)
            if p then
                local d = (p - myPos).Magnitude
                if d <= CFG.HuntRadius and d < bestDist then
                    best, bestDist = obj, d
                end
            end
        end
    end
    return best, bestDist
end

-- ═════════ УДАР / КОПАНИЕ / ПОДНЯТИЕ ═════════
-- Спамим ВСЕ возможные действия на позиции червя:
-- - fireclickdetector на всех CD внутри червя (и на близких объектах для dig)
-- - fireproximityprompt на всех prompt'ах в черве (E в игре, но fire напрямую)
-- - VU клик по экранной точке червя (реальный клик)
-- - VU E press (для pickup)
local function spamWorm(worm)
    if not worm or not worm.Parent then return end
    local wp = getObjPos(worm)
    if not wp then return end
    local myPos = getMyPos()
    if (wp - myPos).Magnitude > CFG.KillDistance + 8 then return end

    -- 1. Fire ALL ClickDetectors внутри червя (hit)
    if API.fireclickdetector then
        local ok2, desc = pcall(function() return worm:GetDescendants() end)
        if ok2 and desc then
            for _, d in ipairs(desc) do
                if d:IsA("ClickDetector") and d.Enabled ~= false then
                    pcall(function() fireclickdetector(d, 10) end)
                end
            end
        end
    end

    -- 2. Fire ALL ClickDetectors в радиусе (для dig на земле)
    if API.fireclickdetector then
        local okR, parts = pcall(function()
            local params = OverlapParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            local ch = getChar()
            if ch then params.FilterDescendantsInstances = {ch} end
            return WS:GetPartBoundsInRadius(wp, CFG.DigRadius, params)
        end)
        if okR and parts then
            for _, part in ipairs(parts) do
                local okD, desc = pcall(function() return part:GetDescendants() end)
                if okD and desc then
                    for _, d in ipairs(desc) do
                        if d:IsA("ClickDetector") and d.Enabled ~= false then
                            pcall(function() fireclickdetector(d, 10) end)
                        end
                    end
                end
                -- ClickDetector прямо на парте
                local cd = part:FindFirstChildOfClass("ClickDetector")
                if cd and cd.Enabled ~= false then
                    pcall(function() fireclickdetector(cd, 10) end)
                end
            end
        end
    end

    -- 3. Fire ALL ProximityPrompt внутри червя (pickup E)
    if API.fireproximityprompt then
        local ok2, desc = pcall(function() return worm:GetDescendants() end)
        if ok2 and desc then
            for _, d in ipairs(desc) do
                if d:IsA("ProximityPrompt") and d.Enabled then
                    pcall(function() fireproximityprompt(d) end)
                end
            end
        end
    end

    -- 4. VU клик по экранной позиции (real click)
    if VU and vu_ok then
        local cam = WS.CurrentCamera
        if cam then
            local okV, sp = pcall(function()
                return cam:WorldToViewportPoint(wp)
            end)
            if okV and sp and sp.Z > 0 then
                pcall(function()
                    VU:CaptureController()
                    VU:Button1Down(Vector2.new(sp.X, sp.Y))
                    task.wait(0.02)
                    VU:Button1Up(Vector2.new(sp.X, sp.Y))
                end)
            end
        end
    end
end

local function pressE()
    if VU and vu_ok then
        pcall(function() VU:CaptureController(); VU:KeyPress(Enum.KeyCode.E) end)
        return true
    end
    if VIM and vim_ok then
        pcall(function()
            VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
            task.wait(0.05)
            VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
        end)
        return true
    end
    return false
end

-- ═════════ ОХОТА НА ОДНОГО ЧЕРВЯ ═════════
local function huntOne()
    local worm, dist = findNearestWorm()
    if not worm then
        S.StatusText = "червей нет — жду"
        S.CurrentPhase = "idle"
        return false, "no-worm"
    end

    S.CurrentWorm = worm
    S.CurrentPhase = "dig"
    S.StartHP = getWormHP(worm)
    S.LastHP = S.StartHP
    S.StatusText = ("→ %s (%.0fm)"):format(worm.Name, dist)

    local hum = getHum()
    if not hum then return false, "no-char" end

    local origWS = hum.WalkSpeed
    hum.WalkSpeed = CFG.RunSpeed

    local t0 = tick()
    local lastClick = 0
    local lastE = 0
    local lastRepath = 0
    local caught = false
    local prevY = nil
    local phaseDetected = "dig"

    while tick() - t0 < CFG.MaxHuntTime do
        if not S.Running then
            hum.WalkSpeed = origWS
            return false, "stopped"
        end
        if not worm or not worm.Parent then
            caught = true
            break
        end

        local wp = getObjPos(worm)
        if not wp then
            caught = true
            break
        end

        local myPos = getMyPos()
        local d = (wp - myPos).Magnitude

        -- Детект фазы через HP
        local hp = getWormHP(worm)
        if hp ~= nil then
            S.LastHP = hp
            if S.StartHP and hp < S.StartHP then
                if hp <= 0 then
                    phaseDetected = "pickup"
                else
                    phaseDetected = "hit"
                end
            else
                phaseDetected = "dig"
            end
        else
            -- HP нет — смотрим по Y позиции
            if prevY then
                if wp.Y > prevY + 1 then
                    phaseDetected = "hit"
                elseif wp.Y < prevY - 1 and phaseDetected == "hit" then
                    phaseDetected = "pickup"
                end
            end
            prevY = wp.Y
        end
        S.CurrentPhase = phaseDetected

        if d <= CFG.KillDistance then
            -- Близко — спамим всё
            S.StatusText = ("%s %s"):format(phaseDetected, worm.Name)

            if tick() - lastClick > CFG.ClickInterval then
                lastClick = tick()
                spamWorm(worm)
            end

            -- E жмём когда кажется что умер/упал
            if (phaseDetected == "pickup" or phaseDetected == "hit") and tick() - lastE > CFG.EInterval then
                lastE = tick()
                pressE()
            end

            -- Плюс E на всякий случай даже в dig (если вдруг pickable сразу)
            if phaseDetected == "dig" and tick() - lastE > 1.0 then
                lastE = tick()
                pressE()
            end
        else
            -- Далеко — бежим
            if tick() - lastRepath > 0.2 then
                lastRepath = tick()
                pcall(function() hum:MoveTo(wp) end)
            end
        end

        task.wait(0.05)
    end

    pcall(function() hum.WalkSpeed = origWS end)

    if caught then
        S.TotalCaught = S.TotalCaught + 1
        S.LastCaught = worm and worm.Name or "?"
        sound(SFX.ok)
        log(("✓ собран (всего: %d)"):format(S.TotalCaught))
        return true, "caught"
    else
        S.TotalFailed = S.TotalFailed + 1
        log(("✗ провал: %s"):format(worm and worm.Name or "?"))
        return false, "timeout"
    end
end

local function startHunt()
    if S.HuntThread then return end
    S.Running = true
    log("=== СТАРТ ===")
    S.StatusText = "поиск..."

    S.HuntThread = task.spawn(function()
        while S.Running do
            local ok2, why = huntOne()
            if not ok2 and why == "no-worm" then
                task.wait(1)
            elseif not ok2 and why == "stopped" then
                break
            elseif ok2 then
                task.wait(0.3)
            else
                task.wait(0.5)
            end
        end
        S.StatusText = "остановлено"
        S.Running = false
        S.HuntThread = nil
    end)
end

local function stopHunt()
    S.Running = false
    if S.HuntThread then pcall(task.cancel, S.HuntThread); S.HuntThread = nil end
    S.StatusText = "остановлено"
    local hum = getHum()
    if hum then pcall(function() hum.WalkSpeed = CFG.NormalSpeed end) end
    log("=== СТОП ===")
end

-- ═════════ UI ═════════
local C = {
    bg=Color3.fromRGB(10,10,14), bgDeep=Color3.fromRGB(6,6,10), card=Color3.fromRGB(20,20,28),
    card2=Color3.fromRGB(28,28,40),
    accent=Color3.fromRGB(168,85,247),
    cyan=Color3.fromRGB(34,211,238), green=Color3.fromRGB(34,197,94), red=Color3.fromRGB(239,68,68),
    gold=Color3.fromRGB(250,204,21), orange=Color3.fromRGB(251,146,60),
    text=Color3.fromRGB(240,240,248), text2=Color3.fromRGB(180,180,200),
    dim=Color3.fromRGB(120,120,140), border=Color3.fromRGB(48,48,68),
}

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = parent
    return o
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

local PG = LP:FindFirstChildOfClass("PlayerGui")
if not PG then
    local t0 = tick()
    while tick() - t0 < 10 and not PG do
        task.wait(0.1)
        PG = LP:FindFirstChildOfClass("PlayerGui")
    end
end
if not PG then warn("[WormClicker] нет PlayerGui"); return end

for _, o in ipairs(PG:GetChildren()) do
    if o:IsA("ScreenGui") and (o.Name == "KaisarWormClicker" or o.Name == "KaisarWormClickerV2") then
        pcall(function() o:Destroy() end)
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "KaisarWormClickerV2"
gui.ResetOnSpawn = false
gui.DisplayOrder = 150
pcall(function() gui.ZIndexBehavior = Enum.ZIndexBehavior.Global end)
pcall(function() gui.IgnoreGuiInset = true end)
gui.Parent = PG

local WIN_W, WIN_H = 320, 420
local win = mk("Frame", {
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0, 12, 0.5, -WIN_H/2),
    BackgroundColor3 = C.bg, BorderSizePixel = 0,
    Active = true, ClipsDescendants = true, ZIndex = 50,
}, gui)
round(win, 14); stroke(win, C.border, 1, 0.2)

local header = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = C.card,
    BorderSizePixel = 0, ZIndex = 51,
}, win)
round(header, 14)

local accentBar = mk("Frame", {
    Size = UDim2.new(1, -4, 0, 3), Position = UDim2.new(0, 2, 0, 0),
    BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 55,
}, header)
round(accentBar, 2)

local logoF = mk("Frame", {
    Size = UDim2.new(0, 32, 0, 32), Position = UDim2.new(0, 12, 0, 10),
    BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 52,
}, header)
round(logoF, 8)
mk("TextLabel", {
    Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
    Text = "🐛", Font = Enum.Font.GothamBlack, TextSize = 18,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 53,
}, logoF)

local title = mk("TextLabel", {
    Size = UDim2.new(1, -120, 0, 18), Position = UDim2.new(0, 52, 0, 10),
    BackgroundTransparency = 1, Text = "WORM CLICKER v2",
    TextColor3 = C.text, Font = Enum.Font.GothamBlack, TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53,
}, header)

local statusLbl = mk("TextLabel", {
    Size = UDim2.new(1, -120, 0, 14), Position = UDim2.new(0, 52, 0, 28),
    BackgroundTransparency = 1, Text = "idle",
    TextColor3 = C.cyan, Font = Enum.Font.GothamSemibold, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53,
}, header)

local toggleBtn = mk("TextButton", {
    Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, -34, 0.5, -13),
    BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = "▶",
    TextColor3 = C.green, Font = Enum.Font.GothamBold, TextSize = 14,
    AutoButtonColor = false, Active = true, ZIndex = 54,
}, header)
round(toggleBtn, 7); stroke(toggleBtn, C.green, 1, 0.3)

-- Stats
local statsRow = mk("Frame", {
    Size = UDim2.new(1, -20, 0, 76), Position = UDim2.new(0, 10, 0, 62),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 51,
}, win)
round(statsRow, 8); stroke(statsRow, C.border, 1, 0.4); pad(statsRow, 8)

local caughtLbl = mk("TextLabel", {
    Size = UDim2.new(1/2, 0, 0, 18), Position = UDim2.new(0, 0, 0, 0),
    BackgroundTransparency = 1, Text = "✓ собрано: 0",
    TextColor3 = C.green, Font = Enum.Font.GothamBold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
}, statsRow)

local failedLbl = mk("TextLabel", {
    Size = UDim2.new(1/2, 0, 0, 18), Position = UDim2.new(1/2, 0, 0, 0),
    BackgroundTransparency = 1, Text = "✗ провал: 0",
    TextColor3 = C.red, Font = Enum.Font.GothamBold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
}, statsRow)

local phaseLbl = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 22),
    BackgroundTransparency = 1, Text = "фаза: idle",
    TextColor3 = C.gold, Font = Enum.Font.GothamBold, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
}, statsRow)

local hpLbl = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 0, 40),
    BackgroundTransparency = 1, Text = "HP: —",
    TextColor3 = C.orange, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
}, statsRow)

local targetLbl = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 0, 56),
    BackgroundTransparency = 1, Text = "цель: —",
    TextColor3 = C.dim, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
}, statsRow)

-- Log
local logScroll = mk("ScrollingFrame", {
    Size = UDim2.new(1, -20, 0, 210), Position = UDim2.new(0, 10, 0, 148),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0,
    CanvasSize = UDim2.new(0, 0, 0, 0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, ZIndex = 51,
}, win)
round(logScroll, 6); stroke(logScroll, C.border, 1, 0.4); pad(logScroll, 6)
pcall(function() logScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, logScroll)

local logLbl = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1,
    Text = "", TextColor3 = C.text2,
    Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, ZIndex = 52,
}, logScroll)

-- Drag
do
    local dragging, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true; ds = i.Position; sp = win.Position
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end)
end

toggleBtn.MouseButton1Click:Connect(function()
    if S.Running then
        stopHunt()
        toggleBtn.Text = "▶"
        toggleBtn.TextColor3 = C.green
        local s = toggleBtn:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.green end
    else
        startHunt()
        toggleBtn.Text = "■"
        toggleBtn.TextColor3 = C.red
        local s = toggleBtn:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.red end
    end
end)

-- Update UI
task.spawn(function()
    while gui and gui.Parent do
        task.wait(0.2)
        pcall(function()
            caughtLbl.Text = ("✓ собрано: %d"):format(S.TotalCaught)
            failedLbl.Text = ("✗ провал: %d"):format(S.TotalFailed)
            phaseLbl.Text = ("фаза: %s"):format(S.CurrentPhase or "idle")
            local phaseColor = C.gold
            if S.CurrentPhase == "hit" then phaseColor = C.orange
            elseif S.CurrentPhase == "pickup" then phaseColor = C.green
            elseif S.CurrentPhase == "dig" then phaseColor = C.cyan
            end
            phaseLbl.TextColor3 = phaseColor

            if S.LastHP ~= nil then
                hpLbl.Text = ("HP: %s"):format(tostring(S.LastHP))
                hpLbl.TextColor3 = S.LastHP <= 0 and C.green or C.orange
            else
                hpLbl.Text = "HP: —"
                hpLbl.TextColor3 = C.dim
            end

            statusLbl.Text = S.StatusText
            statusLbl.TextColor3 = S.Running and C.green or C.cyan

            local worm = S.CurrentWorm
            if worm and worm.Parent then
                local p = getObjPos(worm)
                if p then
                    local d = (p - getMyPos()).Magnitude
                    targetLbl.Text = ("цель: %s (%.0fm)"):format(worm.Name, d)
                    targetLbl.TextColor3 = C.gold
                end
            else
                targetLbl.Text = "цель: —"
                targetLbl.TextColor3 = C.dim
            end

            local lines = {}
            for i = 1, math.min(20, #S.LogLines) do
                table.insert(lines, S.LogLines[i])
            end
            logLbl.Text = table.concat(lines, "\n")
        end)
    end
end)

-- Hotkey
UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.F9 then
        if S.Running then
            stopHunt()
            toggleBtn.Text = "▶"
            toggleBtn.TextColor3 = C.green
        else
            startHunt()
            toggleBtn.Text = "■"
            toggleBtn.TextColor3 = C.red
        end
    end
end)

log("WormClicker v2 готов · "..CFG.WormName)
log("спамит: clickdetector + prompt + VU click + E")
log("нажми ▶ или F9")

end)

if ok then print("[Kaisar WormClicker v2] ✓ OK")
else warn("[Kaisar WormClicker v2] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
