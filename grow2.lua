-- Lua / Luau, Roblox, Solara executor, auto-buy (fast hook + close button)

local Players = game:GetService("Players")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- ============================================================================
-- 1. РОДИТЕЛЬ GUI
-- ============================================================================
local guiParent
if gethui then
    local ok, hui = pcall(gethui)
    if ok and hui then guiParent = hui end
end
if not guiParent then
    local ok, core = pcall(function() return game:GetService("CoreGui") end)
    if ok and core then guiParent = core end
end
if not guiParent then guiParent = LocalPlayer:WaitForChild("PlayerGui") end

pcall(function()
    local old = guiParent:FindFirstChild("KaisarAutoBuyUI")
    if old then old:Destroy() end
end)

-- ============================================================================
-- 2. СОСТОЯНИЕ
-- ============================================================================
local state = {
    armed = false,
    looping = false,
    playing = false,
    antiAfk = false,
    logAll = false,
    captured = {},
    loopThread = nil,
    antiAfkConn = nil,
    hookInitialized = false,
    oldNamecall = nil,
    aliveLabel = nil,
    statusLabel = nil,
    lastSeen = "",
}

local noiseWords = {
    "move","walk","sync","camera","chat","input","anim",
    "char","humanoid","position","velocity","typing","look","equip","unequip",
}

local function isNoise(name)
    local lower = name:lower()
    for _, w in ipairs(noiseWords) do
        if lower:find(w, 1, true) then return true end
    end
    return false
end

-- ============================================================================
-- 3. GUI
-- ============================================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "KaisarAutoBuyUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = guiParent

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 400, 0, 540)
Main.Position = UDim2.new(0.5, -200, 0.5, -270)
Main.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)

local Stroke = Instance.new("UIStroke")
Stroke.Color = Color3.fromRGB(60, 60, 75)
Stroke.Thickness = 1.5
Stroke.Parent = Main

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -70, 0, 26)
Title.Position = UDim2.new(0, 12, 0, 8)
Title.BackgroundTransparency = 1
Title.Text = "KAISAR  •  AUTO-BUY"
Title.TextColor3 = Color3.fromRGB(230, 230, 240)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.Parent = Main

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.Position = UDim2.new(1, -34, 0, 8)
CloseBtn.BackgroundColor3 = Color3.fromRGB(60, 30, 30)
CloseBtn.Text = "✕"
CloseBtn.TextColor3 = Color3.fromRGB(255, 200, 200)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 14
CloseBtn.BorderSizePixel = 0
CloseBtn.Parent = Main
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 6)

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -24, 0, 18)
Status.Position = UDim2.new(0, 12, 0, 34)
Status.BackgroundTransparency = 1
Status.Text = "ГОТОВ"
Status.TextColor3 = Color3.fromRGB(120, 200, 120)
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Font = Enum.Font.Gotham
Status.TextSize = 11
Status.Parent = Main
state.statusLabel = Status

local Alive = Instance.new("TextLabel")
Alive.Size = UDim2.new(1, -24, 0, 18)
Alive.Position = UDim2.new(0, 12, 0, 52)
Alive.BackgroundTransparency = 1
Alive.Text = "HOOK: idle"
Alive.TextColor3 = Color3.fromRGB(140, 140, 160)
Alive.TextXAlignment = Enum.TextXAlignment.Left
Alive.Font = Enum.Font.Code
Alive.TextSize = 10
Alive.Parent = Main
state.aliveLabel = Alive

local function makeButton(text, pos, size, color)
    local b = Instance.new("TextButton")
    b.Size = size
    b.Position = pos
    b.BackgroundColor3 = color
    b.Text = text
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.BorderSizePixel = 0
    b.Parent = Main
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    return b
end

local ArmBtn      = makeButton("●  ЗАХВАТ",      UDim2.new(0, 12,  0, 78),  UDim2.new(0, 184, 0, 36), Color3.fromRGB(200, 50, 50))
local DisarmBtn   = makeButton("■  СТОП",        UDim2.new(0, 204, 0, 78),  UDim2.new(0, 184, 0, 36), Color3.fromRGB(60, 60, 75))
local PlayOnceBtn = makeButton("▶  ОДИН РАЗ",    UDim2.new(0, 12,  0, 122), UDim2.new(0, 184, 0, 36), Color3.fromRGB(50, 120, 200))
local LoopBtn     = makeButton("⟳  ЦИКЛ: ВЫКЛ",  UDim2.new(0, 204, 0, 122), UDim2.new(0, 184, 0, 36), Color3.fromRGB(40, 40, 50))
local ClearBtn    = makeButton("✕  ОЧИСТИТЬ",    UDim2.new(0, 12,  0, 166), UDim2.new(0, 90,  0, 30), Color3.fromRGB(80, 50, 50))
local LogAllBtn   = makeButton("LOG ALL: ВЫКЛ",  UDim2.new(0, 108, 0, 166), UDim2.new(0, 90,  0, 30), Color3.fromRGB(40, 40, 50))
local AntiAfkBtn  = makeButton("АНТИ-АФК: ВЫКЛ", UDim2.new(0, 204, 0, 166), UDim2.new(0, 184, 0, 30), Color3.fromRGB(40, 40, 50))

local DelayLabel = Instance.new("TextLabel")
DelayLabel.Size = UDim2.new(0, 90, 0, 18)
DelayLabel.Position = UDim2.new(0, 12, 0, 204)
DelayLabel.BackgroundTransparency = 1
DelayLabel.Text = "ЗАДЕРЖКА:"
DelayLabel.TextColor3 = Color3.fromRGB(180, 180, 190)
DelayLabel.TextXAlignment = Enum.TextXAlignment.Left
DelayLabel.Font = Enum.Font.Gotham
DelayLabel.TextSize = 10
DelayLabel.Parent = Main

local DelayBox = Instance.new("TextBox")
DelayBox.Size = UDim2.new(0, 60, 0, 20)
DelayBox.Position = UDim2.new(0, 96, 0, 203)
DelayBox.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
DelayBox.Text = "0.5"
DelayBox.TextColor3 = Color3.fromRGB(230, 230, 240)
DelayBox.Font = Enum.Font.Gotham
DelayBox.TextSize = 11
DelayBox.BorderSizePixel = 0
DelayBox.Parent = Main
Instance.new("UICorner", DelayBox).CornerRadius = UDim.new(0, 6)

local ListFrame = Instance.new("ScrollingFrame")
ListFrame.Size = UDim2.new(1, -24, 0, 300)
ListFrame.Position = UDim2.new(0, 12, 0, 230)
ListFrame.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
ListFrame.BorderSizePixel = 0
ListFrame.ScrollBarThickness = 6
ListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ListFrame.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
ListFrame.Parent = Main
Instance.new("UICorner", ListFrame).CornerRadius = UDim.new(0, 8)

local ListLayout = Instance.new("UIListLayout")
ListLayout.Padding = UDim.new(0, 4)
ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
ListLayout.Parent = ListFrame

-- ============================================================================
-- 4. УТИЛИТЫ
-- ============================================================================
local function setStatus(text, color)
    Status.Text = text
    Status.TextColor3 = color or Color3.fromRGB(120, 200, 120)
end

local function summarize(args)
    local n = args.n
    local parts = {}
    for i = 1, math.min(n, 4) do
        local v = args[i]
        local t = typeof(v)
        if t == "string" then
            table.insert(parts, string.format("%q", v:sub(1, 18)))
        elseif t == "number" or t == "boolean" then
            table.insert(parts, tostring(v))
        elseif t == "Instance" then
            table.insert(parts, v.Name)
        elseif t == "table" then
            table.insert(parts, "{...}")
        else
            table.insert(parts, t)
        end
    end
    if n > 4 then table.insert(parts, "…") end
    return table.concat(parts, ", ")
end

local function makeRow(cap, index)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -8, 0, 34)
    row.BackgroundColor3 = cap.enabled and Color3.fromRGB(38, 38, 48) or Color3.fromRGB(24, 24, 30)
    row.BorderSizePixel = 0
    row.LayoutOrder = index
    row.Parent = ListFrame
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

    local cb = Instance.new("TextButton")
    cb.Size = UDim2.new(0, 26, 0, 26)
    cb.Position = UDim2.new(0, 4, 0.5, -13)
    cb.BackgroundColor3 = cap.enabled and Color3.fromRGB(60, 180, 80) or Color3.fromRGB(60, 60, 70)
    cb.Text = cap.enabled and "✓" or ""
    cb.TextColor3 = Color3.fromRGB(255, 255, 255)
    cb.Font = Enum.Font.GothamBold
    cb.TextSize = 14
    cb.BorderSizePixel = 0
    cb.Parent = row
    Instance.new("UICorner", cb).CornerRadius = UDim.new(0, 6)

    local nameLabel = Instance.new("TextLabel")
    nameLabel.Size = UDim2.new(1, -90, 0, 16)
    nameLabel.Position = UDim2.new(0, 36, 0, 2)
    nameLabel.BackgroundTransparency = 1
    nameLabel.Text = cap.name .. "  [" .. cap.method .. "]"
    nameLabel.TextColor3 = Color3.fromRGB(230, 230, 240)
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.TextSize = 11
    nameLabel.Parent = row

    local argsLabel = Instance.new("TextLabel")
    argsLabel.Size = UDim2.new(1, -90, 0, 14)
    argsLabel.Position = UDim2.new(0, 36, 0, 18)
    argsLabel.BackgroundTransparency = 1
    argsLabel.Text = summarize(cap.args)
    argsLabel.TextColor3 = Color3.fromRGB(140, 140, 160)
    argsLabel.TextXAlignment = Enum.TextXAlignment.Left
    argsLabel.Font = Enum.Font.Gotham
    argsLabel.TextSize = 10
    argsLabel.TextTruncate = Enum.TextTruncate.AtEnd
    argsLabel.Parent = row

    local fireBtn = Instance.new("TextButton")
    fireBtn.Size = UDim2.new(0, 42, 0, 22)
    fireBtn.Position = UDim2.new(1, -46, 0.5, -11)
    fireBtn.BackgroundColor3 = Color3.fromRGB(50, 120, 200)
    fireBtn.Text = "FIRE"
    fireBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    fireBtn.Font = Enum.Font.GothamBold
    fireBtn.TextSize = 10
    fireBtn.BorderSizePixel = 0
    fireBtn.Parent = row
    Instance.new("UICorner", fireBtn).CornerRadius = UDim.new(0, 6)

    cb.MouseButton1Click:Connect(function()
        cap.enabled = not cap.enabled
        cb.BackgroundColor3 = cap.enabled and Color3.fromRGB(60, 180, 80) or Color3.fromRGB(60, 60, 70)
        cb.Text = cap.enabled and "✓" or ""
        row.BackgroundColor3 = cap.enabled and Color3.fromRGB(38, 38, 48) or Color3.fromRGB(24, 24, 30)
    end)

    fireBtn.MouseButton1Click:Connect(function()
        pcall(function()
            if cap.method == "FireServer" then
                cap.remote:FireServer(table.unpack(cap.args, 1, cap.args.n))
            else
                cap.remote:InvokeServer(table.unpack(cap.args, 1, cap.args.n))
            end
        end)
    end)
end

local function clearList()
    for _, c in ipairs(ListFrame:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
end

-- ============================================================================
-- 5. ЗАХВАТ
-- ============================================================================
local function doCapture(self, method, ...)
    if state.playing then return end  -- не ловим свои же вызовы при воспроизведении

    local name = "?"
    pcall(function()
        if typeof(self) == "Instance" then name = self.Name end
    end)

    if not state.logAll and isNoise(name) then return end

    local args = table.pack(...)
    local cap = {
        remote = self,
        method = method,
        args = args,
        name = name,
        enabled = true,
    }
    state.captured[#state.captured + 1] = cap
    makeRow(cap, #state.captured)

    if state.aliveLabel then
        state.aliveLabel.Text = "HOOK: " .. method .. ":" .. name
        state.aliveLabel.TextColor3 = Color3.fromRGB(100, 220, 100)
    end
    setStatus(string.format("ЗАХВАЧЕНО: %d", #state.captured), Color3.fromRGB(255, 180, 80))
end

-- ============================================================================
-- 6. ХУК (БЫСТРЫЙ ПУТЬ)
-- ============================================================================
local function installHook()
    if state.hookInitialized then return end

    local ok = pcall(function()
        local mt = getrawmetatable(game)
        if not mt then error("getrawmetatable nil") end
        local old = mt.__namecall
        if not old then error("no __namecall") end
        state.oldNamecall = old
        setreadonly(mt, false)
        mt.__namecall = function(self, ...)
            local method = getnamecallmethod()
            -- БЫСТРЫЙ ПУТЬ: 99.9% вызовов сразу уходят дальше
            if method == "FireServer" or method == "InvokeServer" then
                if state.armed and not state.playing then
                    pcall(doCapture, self, method, ...)
                elseif state.aliveLabel then
                    -- редкий диагностический апдейт: только когда имя новое
                    local ok2, name = pcall(function()
                        if typeof(self) == "Instance" then return self.Name end
                        return "?"
                    end)
                    if ok2 and name and name ~= state.lastSeen then
                        state.lastSeen = name
                        state.aliveLabel.Text = "HOOK: " .. method .. ":" .. name
                        state.aliveLabel.TextColor3 = Color3.fromRGB(100, 220, 100)
                    end
                end
            end
            return old(self, ...)
        end
        setreadonly(mt, true)
        state.hookInitialized = true
    end)

    if not ok then
        local ok2, err2 = pcall(function()
            local old
            old = hookmetamethod(game, "__namecall", function(self, ...)
                local method = getnamecallmethod()
                if method == "FireServer" or method == "InvokeServer" then
                    if state.armed and not state.playing then
                        pcall(doCapture, self, method, ...)
                    end
                end
                return old(self, ...)
            end)
            state.oldNamecall = old
            state.hookInitialized = true
        end)
        if not ok2 then
            setStatus("ХУК НЕ ВСТАЛ: " .. tostring(err2), Color3.fromRGB(255, 80, 80))
            return
        end
    end

    setStatus("ХУК УСТАНОВЛЕН", Color3.fromRGB(120, 200, 120))
end

local function uninstallHook()
    if not state.hookInitialized then return end
    pcall(function()
        local mt = getrawmetatable(game)
        if mt and state.oldNamecall then
            setreadonly(mt, false)
            mt.__namecall = state.oldNamecall
            setreadonly(mt, true)
        end
    end)
    state.hookInitialized = false
    state.oldNamecall = nil
end

-- ============================================================================
-- 7. ВОСПРОИЗВЕДЕНИЕ
-- ============================================================================
local function fireAll()
    local delay = tonumber(DelayBox.Text) or 0.5
    state.playing = true
    local ok = pcall(function()
        for _, cap in ipairs(state.captured) do
            if not state.playing then break end
            if cap.enabled then
                pcall(function()
                    if cap.method == "FireServer" then
                        cap.remote:FireServer(table.unpack(cap.args, 1, cap.args.n))
                    else
                        cap.remote:InvokeServer(table.unpack(cap.args, 1, cap.args.n))
                    end
                end)
                task.wait(delay)
            end
        end
    end)
    state.playing = false
    return ok
end

local function startLoop()
    if #state.captured == 0 then
        setStatus("НЕЧЕГО ВОСПРОИЗВОДИТЬ", Color3.fromRGB(200, 180, 80))
        return
    end
    if state.looping then return end
    state.looping = true
    LoopBtn.Text = "⟳  ЦИКЛ: ВКЛ"
    LoopBtn.BackgroundColor3 = Color3.fromRGB(40, 120, 60)
    setStatus("ЦИКЛ АКТИВЕН", Color3.fromRGB(80, 200, 120))

    state.loopThread = task.spawn(function()
        while state.looping do
            fireAll()
        end
    end)
end

local function stopLoop()
    state.looping = false
    LoopBtn.Text = "⟳  ЦИКЛ: ВЫКЛ"
    LoopBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    if state.loopThread then
        pcall(function() task.cancel(state.loopThread) end)
        state.loopThread = nil
    end
end

-- ============================================================================
-- 8. АНТИ-АФК
-- ============================================================================
local function enableAntiAfk()
    if state.antiAfkConn then return end
    state.antiAfk = true
    AntiAfkBtn.Text = "АНТИ-АФК: ВКЛ"
    AntiAfkBtn.BackgroundColor3 = Color3.fromRGB(40, 120, 60)

    state.antiAfkConn = LocalPlayer.Idled:Connect(function()
        if not state.antiAfk then return end
        pcall(function()
            VirtualUser:Button2Down(Vector2.new(0, 0), Camera.CFrame)
            task.wait(1)
            VirtualUser:Button2Up(Vector2.new(0, 0), Camera.CFrame)
        end)
    end)

    task.spawn(function()
        while state.antiAfk do
            task.wait(60)
            if not state.antiAfk then break end
            pcall(function()
                VirtualUser:Button2Down(Vector2.new(0, 0), Camera.CFrame)
                task.wait(0.2)
                VirtualUser:Button2Up(Vector2.new(0, 0), Camera.CFrame)
            end)
        end
    end)
end

local function disableAntiAfk()
    state.antiAfk = false
    if state.antiAfkConn then
        state.antiAfkConn:Disconnect()
        state.antiAfkConn = nil
    end
    AntiAfkBtn.Text = "АНТИ-АФК: ВЫКЛ"
    AntiAfkBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
end

-- ============================================================================
-- 9. SHUTDOWN
-- ============================================================================
local function shutdown()
    if state.looping then stopLoop() end
    if state.antiAfk then disableAntiAfk() end
    uninstallHook()
    ScreenGui:Destroy()
end

-- ============================================================================
-- 10. КНОПКИ
-- ============================================================================
ArmBtn.MouseButton1Click:Connect(function()
    installHook()
    state.armed = true
    ArmBtn.BackgroundColor3 = Color3.fromRGB(140, 30, 30)
    setStatus("ЗАХВАТ АКТИВЕН — ПОКУПАЙ", Color3.fromRGB(255, 80, 80))
end)

DisarmBtn.MouseButton1Click:Connect(function()
    state.armed = false
    ArmBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    if state.looping then stopLoop() end
    -- прокрутить список к концу, чтобы показать все захваченные
    task.defer(function()
        pcall(function()
            if ListFrame.AbsoluteCanvasSize.Y > ListFrame.AbsoluteSize.Y then
                ListFrame.CanvasPosition = Vector2.new(0, ListFrame.AbsoluteCanvasSize.Y)
            end
        end)
    end)
    setStatus(string.format("ОСТАНОВЛЕНО • ЗАХВАЧЕНО: %d", #state.captured), Color3.fromRGB(120, 200, 120))
end)

PlayOnceBtn.MouseButton1Click:Connect(function()
    if state.looping then return end
    if #state.captured == 0 then
        setStatus("НЕЧЕГО ВОСПРОИЗВОДИТЬ", Color3.fromRGB(200, 180, 80))
        return
    end
    setStatus("ОДИН ПРОХОД...", Color3.fromRGB(80, 180, 255))
    task.spawn(function()
        fireAll()
        setStatus(string.format("ГОТОВО • ПОКУПОК: %d", #state.captured), Color3.fromRGB(120, 200, 120))
    end)
end)

LoopBtn.MouseButton1Click:Connect(function()
    if state.looping then
        stopLoop()
        setStatus(string.format("ЦИКЛ ОСТАНОВЛЕН • ЗАХВАЧЕНО: %d", #state.captured), Color3.fromRGB(120, 200, 120))
    else
        startLoop()
    end
end)

ClearBtn.MouseButton1Click:Connect(function()
    if state.looping then stopLoop() end
    state.captured = {}
    state.lastSeen = ""
    clearList()
    setStatus("ОЧИЩЕНО", Color3.fromRGB(120, 200, 120))
end)

LogAllBtn.MouseButton1Click:Connect(function()
    state.logAll = not state.logAll
    LogAllBtn.Text = "LOG ALL: " .. (state.logAll and "ВКЛ" or "ВЫКЛ")
    LogAllBtn.BackgroundColor3 = state.logAll and Color3.fromRGB(120, 90, 30) or Color3.fromRGB(40, 40, 50)
end)

AntiAfkBtn.MouseButton1Click:Connect(function()
    if state.antiAfk then disableAntiAfk() else enableAntiAfk() end
end)

CloseBtn.MouseButton1Click:Connect(function()
    shutdown()
end)

setStatus("ГОТОВ — НАЖМИ ЗАХВАТ", Color3.fromRGB(120, 200, 120))
