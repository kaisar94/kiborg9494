-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Worm ESP — поиск и подсветка червяков

print("[Kaisar WormESP] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local LP = Players.LocalPlayer
local WS = workspace

-- ═════════ НАСТРОЙКИ ═════════
local CFG = {
    Enabled = true,
    ShowNames = true,
    ShowDistances = true,
    ShowTracers = false,
    HighlightColor = Color3.fromRGB(255, 100, 100),
    TextColor = Color3.fromRGB(255, 255, 255),
    UpdateInterval = 0.5,    -- сек между обновлениями
    MaxDistance = 5000,      -- studs
    Keywords = {"worm", "черв", "snake", "змея"},
}

local S = {
    activeHighlights = {},  -- [obj] = {highlight=, billboard=, line=}
    knownWorms = {},        -- [obj] = lastPos
    wormCount = 0,
    lastScan = 0,
}

-- ═════════ ЦВЕТА UI ═════════
local C = {
    bg=Color3.fromRGB(10,10,14), card=Color3.fromRGB(20,20,28), card2=Color3.fromRGB(28,28,40),
    accent=Color3.fromRGB(168,85,247), cyan=Color3.fromRGB(34,211,238),
    green=Color3.fromRGB(34,197,94), red=Color3.fromRGB(239,68,68),
    gold=Color3.fromRGB(250,204,21), text=Color3.fromRGB(240,240,248),
    text2=Color3.fromRGB(180,180,200), dim=Color3.fromRGB(120,120,140),
    border=Color3.fromRGB(48,48,68), border2=Color3.fromRGB(64,64,92),
}

-- ═════════ UI HELPERS ═════════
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
local function gradTri(o, c1, c2, c3, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(0.5, c2), ColorSequenceKeypoint.new(1, c3)})
    g.Rotation = rot or 90; g.Parent = o; return g
end
local function tween(o, ti, props) local t = TweenSvc:Create(o, ti, props); t:Play(); return t end
local function fmtDist(d) if d >= 1000 then return ("%.1fkm"):format(d/1000) end return ("%.0fm"):format(d) end

-- ═════════ ПОИСК ЧЕРВЯКОВ ═════════
local function isWorm(obj)
    if not obj or not obj.Parent then return false end
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    local nameLower = string.lower(obj.Name)
    for _, kw in ipairs(CFG.Keywords) do
        if string.find(nameLower, kw, 1, true) then return true end
    end
    return false
end

local function getWormPos(obj)
    local ok2, pos = pcall(function()
        if obj:IsA("BasePart") then return obj.Position end
        if obj:IsA("Model") then
            local pp = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
            return pp and pp.Position
        end
        return nil
    end)
    return ok2 and pos or nil
end

local function getMyPos()
    local char = LP.Character
    if not char then return Vector3.zero end
    local root = char:FindFirstChild("HumanoidRootPart")
    return root and root.Position or Vector3.zero
end

-- ═════════ ESP ДЛЯ ОДНОГО ЧЕРВЯКА ═════════
local function createHighlight(obj)
    if S.activeHighlights[obj] then return S.activeHighlights[obj] end

    local data = {}

    -- Highlight (сквозь стены)
    local hl = Instance.new("Highlight")
    hl.Name = "KaisarWormHL"
    hl.FillColor = CFG.HighlightColor
    hl.OutlineColor = CFG.HighlightColor
    hl.FillTransparency = 0.5
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = obj
    pcall(function() hl.Parent = game:GetService("CoreGui") end)
    if not hl.Parent then pcall(function() hl.Parent = LP:FindFirstChildOfClass("PlayerGui") end) end
    data.highlight = hl

    -- Billboard над головой
    local bb = Instance.new("BillboardGui")
    bb.Name = "KaisarWormBB"
    bb.Size = UDim2.new(0, 200, 0, 50)
    bb.StudsOffset = Vector3.new(0, 5, 0)
    bb.AlwaysOnTop = true
    bb.Adornee = obj
    pcall(function() bb.Parent = game:GetService("CoreGui") end)
    if not bb.Parent then pcall(function() bb.Parent = LP:FindFirstChildOfClass("PlayerGui") end) end

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, 0, 0.5, 0)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Text = obj.Name
    nameLbl.TextColor3 = CFG.TextColor
    nameLbl.TextStrokeTransparency = 0
    nameLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 14
    nameLbl.TextXAlignment = Enum.TextXAlignment.Center
    nameLbl.Parent = bb
    data.nameLbl = nameLbl

    local distLbl = Instance.new("TextLabel")
    distLbl.Size = UDim2.new(1, 0, 0.5, 0)
    distLbl.Position = UDim2.new(0, 0, 0.5, 0)
    distLbl.BackgroundTransparency = 1
    distLbl.Text = "?"
    distLbl.TextColor3 = CFG.HighlightColor
    distLbl.TextStrokeTransparency = 0
    distLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
    distLbl.Font = Enum.Font.GothamBold
    distLbl.TextSize = 12
    distLbl.TextXAlignment = Enum.TextXAlignment.Center
    distLbl.Parent = bb
    data.distLbl = distLbl

    data.billboard = bb
    S.activeHighlights[obj] = data
    return data
end

local function removeHighlight(obj)
    local data = S.activeHighlights[obj]
    if not data then return end
    pcall(function() if data.highlight then data.highlight:Destroy() end end)
    pcall(function() if data.billboard then data.billboard:Destroy() end end)
    pcall(function() if data.line then data.line:Destroy() end end)
    S.activeHighlights[obj] = nil
end

local function removeAllHighlights()
    for obj, _ in pairs(S.activeHighlights) do
        removeHighlight(obj)
    end
    S.activeHighlights = {}
end

-- ═════════ ОБНОВЛЕНИЕ ═════════
local function updateESP()
    if not CFG.Enabled then
        removeAllHighlights()
        S.wormCount = 0
        return
    end

    local myPos = getMyPos()
    local currentWorms = {}
    local count = 0

    -- Сканируем workspace
    local ok2, desc = pcall(function() return WS:GetDescendants() end)
    if not ok2 or not desc then return end

    for _, obj in ipairs(desc) do
        if isWorm(obj) then
            local pos = getWormPos(obj)
            if pos then
                local dist = (pos - myPos).Magnitude
                if dist <= CFG.MaxDistance then
                    currentWorms[obj] = true
                    count = count + 1

                    -- Создаём ESP если нет
                    local data = createHighlight(obj)
                    if data then
                        -- Обновляем дистанцию
                        if data.distLbl and CFG.ShowDistances then
                            data.distLbl.Text = fmtDist(dist)
                            data.distLbl.Visible = true
                        elseif data.distLbl then
                            data.distLbl.Visible = false
                        end
                        -- Имя
                        if data.nameLbl then
                            data.nameLbl.Visible = CFG.ShowNames
                            data.nameLbl.Text = obj.Name
                        end
                        -- Цвет от дистанции
                        local intensity = math.clamp(dist / CFG.MaxDistance, 0.2, 1)
                        if data.highlight then
                            data.highlight.FillColor = CFG.HighlightColor
                            data.highlight.OutlineColor = CFG.HighlightColor
                            data.highlight.FillTransparency = 0.3 + intensity * 0.4
                        end
                    end
                end
            end
        end
    end

    -- Убираем мёртвые
    for obj, _ in pairs(S.activeHighlights) do
        if not currentWorms[obj] or not obj.Parent then
            removeHighlight(obj)
        end
    end

    S.wormCount = count
    S.lastScan = tick()
end

-- ═════════ MAIN LOOP ═════════
task.spawn(function()
    while true do
        task.wait(CFG.UpdateInterval)
        pcall(updateESP)
    end
end)

-- ═════════ UI ═════════
local PG = LP:FindFirstChildOfClass("PlayerGui")
if not PG then
    local t0 = tick()
    while tick() - t0 < 10 and not PG do
        task.wait(0.1)
        PG = LP:FindFirstChildOfClass("PlayerGui")
    end
end
if not PG then warn("[WormESP] нет PlayerGui"); return end

for _, o in ipairs(PG:GetChildren()) do
    if o:IsA("ScreenGui") and o.Name == "KaisarWormESP" then
        pcall(function() o:Destroy() end)
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "KaisarWormESP"
gui.ResetOnSpawn = false
gui.DisplayOrder = 200
pcall(function() gui.ZIndexBehavior = Enum.ZIndexBehavior.Global end)
pcall(function() gui.IgnoreGuiInset = true end)
gui.Parent = PG

-- Малый бейдж (220x80, правый верхний угол)
local W, H = 220, 80
local badge = mk("Frame", {
    Size = UDim2.new(0, W, 0, H),
    Position = UDim2.new(1, -W - 12, 0, 12),
    BackgroundColor3 = C.bg, BorderSizePixel = 0,
    Active = true, ZIndex = 50,
}, gui)
round(badge, 10); stroke(badge, C.gold, 2, 0)

local accentBar = mk("Frame", {
    Size = UDim2.new(0, 3, 1, -16), Position = UDim2.new(0, 6, 0, 8),
    BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 51,
}, badge)
round(accentBar, 2)

local dot = mk("Frame", {
    Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0, 16, 0, 12),
    BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 52,
}, badge)
round(dot, 6)

local title = mk("TextLabel", {
    Size = UDim2.new(1, -80, 0, 16), Position = UDim2.new(0, 36, 0, 10),
    BackgroundTransparency = 1, Text = "Worm ESP · ON",
    TextColor3 = C.gold, Font = Enum.Font.GothamBold, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
}, badge)

local sub = mk("TextLabel", {
    Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 12, 0, 30),
    BackgroundTransparency = 1, Text = "червяков: 0",
    TextColor3 = C.cyan, Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
}, badge)

local info = mk("TextLabel", {
    Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 12, 0, 48),
    BackgroundTransparency = 1, Text = "радиус: 5000 studs",
    TextColor3 = C.text2, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
}, badge)

-- Кнопка настроек
local settingsBtn = mk("TextButton", {
    Size = UDim2.new(0, 20, 0, 20), Position = UDim2.new(1, -48, 0, 8),
    BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = "⚙",
    TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
    AutoButtonColor = false, Active = true, ZIndex = 53,
}, badge)
round(settingsBtn, 4); stroke(settingsBtn, C.border, 1, 0.4)

-- Кнопка toggle
local toggleBtn = mk("TextButton", {
    Size = UDim2.new(0, 20, 0, 20), Position = UDim2.new(1, -24, 0, 8),
    BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = "◉",
    TextColor3 = C.gold, Font = Enum.Font.GothamBold, TextSize = 12,
    AutoButtonColor = false, Active = true, ZIndex = 53,
}, badge)
round(toggleBtn, 4); stroke(toggleBtn, C.gold, 1, 0.4)

-- ═════════ ОКНО НАСТРОЕК ═════════
local WIN_W, WIN_H = 340, 480
local win = mk("Frame", {
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0.5, -WIN_W/2, 0.5, -WIN_H/2),
    BackgroundColor3 = C.bg, BorderSizePixel = 0,
    Active = true, ClipsDescendants = true, ZIndex = 40, Visible = false,
}, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)

local header = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = C.card,
    BorderSizePixel = 0, ZIndex = 41,
}, win)
round(header, 16)

local accentBar2 = mk("Frame", {
    Size = UDim2.new(1, -4, 0, 3), Position = UDim2.new(0, 2, 0, 0),
    BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 45,
}, header)
round(accentBar2, 2); gradTri(accentBar2, C.gold, C.cyan, C.accent, 0)

local titleL = mk("TextLabel", {
    Size = UDim2.new(1, -60, 1, 0), Position = UDim2.new(0, 16, 0, 0),
    BackgroundTransparency = 1, Text = "🐛 WORM ESP",
    TextColor3 = C.text, Font = Enum.Font.GothamBlack, TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 42,
}, header)

local closeBtn = mk("TextButton", {
    Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, -32, 0.5, -13),
    BackgroundColor3 = C.red, BorderSizePixel = 0, Text = "✕",
    TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
    AutoButtonColor = false, Active = true, ZIndex = 43,
}, header)
round(closeBtn, 7)

-- Drag окна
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

-- Скролл с настройками
local scroll = mk("ScrollingFrame", {
    Size = UDim2.new(1, -20, 1, -60), Position = UDim2.new(0, 10, 0, 54),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    CanvasSize = UDim2.new(0, 0, 0, 0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.gold, ZIndex = 42,
}, win)
pcall(function() scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, scroll)

local ord = 1
local function section(txt, col)
    local f = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, LayoutOrder = ord, ZIndex = 43,
    }, scroll)
    round(f, 6); stroke(f, C.border2, 1, 0.5)
    mk("TextLabel", {
        Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1, Text = txt, TextColor3 = col or C.gold,
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 44,
    }, f)
    ord = ord + 1
end

local function toggleSetting(label, init, cb)
    local card = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = ord, ZIndex = 43,
    }, scroll)
    round(card, 6); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", {
        Size = UDim2.new(1, -60, 1, 0), Position = UDim2.new(0, 12, 0, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 44,
    }, card)
    local track = mk("Frame", {
        Size = UDim2.new(0, 38, 0, 20), Position = UDim2.new(1, -48, 0.5, -10),
        BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 44,
    }, card)
    round(track, 10); stroke(track, C.border2, 1, 0.4)
    local knob = mk("Frame", {
        Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(0, 3, 0.5, -7),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 45,
    }, track)
    round(knob, 7)
    local click = mk("TextButton", {
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        Text = "", Active = true, ZIndex = 46,
    }, card)
    local st = { Value = init or false }
    local function render()
        if st.Value then
            tween(track, TweenInfo.new(0.15), { BackgroundColor3 = C.green })
            tween(knob, TweenInfo.new(0.15), { Position = UDim2.new(1, -17, 0.5, -7), BackgroundColor3 = Color3.new(1,1,1) })
        else
            tween(track, TweenInfo.new(0.15), { BackgroundColor3 = C.bg })
            tween(knob, TweenInfo.new(0.15), { Position = UDim2.new(0, 3, 0.5, -7), BackgroundColor3 = C.dim })
        end
    end
    st.Set = function(v, fire)
        st.Value = v and true or false
        render()
        if fire ~= false then pcall(cb, st.Value) end
    end
    render()
    click.MouseButton1Click:Connect(function() st.Set(not st.Value) end)
    ord = ord + 1
    return st
end

local function sliderSetting(label, minv, maxv, def, cb)
    local card = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 42), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = ord, ZIndex = 43,
    }, scroll)
    round(card, 6); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", {
        Size = UDim2.new(1, -80, 0, 14), Position = UDim2.new(0, 12, 0, 4),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamSemibold, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 44,
    }, card)
    local vlbl = mk("TextLabel", {
        Size = UDim2.new(0, 70, 0, 14), Position = UDim2.new(1, -82, 0, 4),
        BackgroundTransparency = 1, Text = tostring(def), TextColor3 = C.gold,
        Font = Enum.Font.GothamBlack, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 44,
    }, card)
    local track = mk("Frame", {
        Size = UDim2.new(1, -24, 0, 5), Position = UDim2.new(0, 12, 0, 26),
        BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 44,
    }, card)
    round(track, 3)
    local fill = mk("Frame", {
        Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.gold,
        BorderSizePixel = 0, ZIndex = 45,
    }, track)
    round(fill, 3)
    local knob = mk("Frame", {
        Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0, -6, 0.5, -6),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 46,
    }, track)
    round(knob, 6)
    local db = mk("TextButton", {
        Size = UDim2.new(1, 20, 1, 20), Position = UDim2.new(0, -10, 0, -8),
        BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 47,
    }, track)
    local st = { Value = def }
    local function setX(x, fire)
        local pct = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        local val = minv + (maxv - minv) * pct
        st.Value = val
        fill.Size = UDim2.new(pct, 0, 1, 0)
        knob.Position = UDim2.new(pct, -6, 0.5, -6)
        vlbl.Text = tostring(math.floor(val))
        if fire ~= false then pcall(cb, val) end
    end
    st.Set = setVal
    function setVal(v, fire)
        v = math.clamp(v or def, minv, maxv)
        local pct = (v - minv) / (maxv - minv)
        st.Value = v
        fill.Size = UDim2.new(pct, 0, 1, 0)
        knob.Position = UDim2.new(pct, -6, 0.5, -6)
        vlbl.Text = tostring(math.floor(v))
        if fire ~= false then pcall(cb, v) end
    end
    setVal(def, false)
    local dg = false
    db.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            dg = true; setX(i.Position.X)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dg and i.UserInputType == Enum.UserInputType.MouseMovement then setX(i.Position.X) end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = false end
    end)
    ord = ord + 1
    return st
end

local function buttonSetting(label, col, cb)
    local b = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = col,
        BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = label,
        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true,
        LayoutOrder = ord, ZIndex = 43,
    }, scroll)
    round(b, 6); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    ord = ord + 1
    return b
end

-- Заполняем UI
section("ОСНОВНОЕ", C.gold)
local enabledToggle
enabledToggle = toggleSetting("ESP включен", CFG.Enabled, function(v)
    CFG.Enabled = v
    title.Text = v and "Worm ESP · ON" or "Worm ESP · OFF"
    title.TextColor3 = v and C.gold or C.dim
    dot.BackgroundColor3 = v and C.gold or C.red
    accentBar.BackgroundColor3 = v and C.gold or C.red
    toggleBtn.TextColor3 = v and C.gold or C.dim
    if not v then removeAllHighlights() end
end)

toggleSetting("Имена", CFG.ShowNames, function(v) CFG.ShowNames = v end)
toggleSetting("Дистанция", CFG.ShowDistances, function(v) CFG.ShowDistances = v end)

section("ФИЛЬТР", C.cyan)
sliderSetting("Радиус (studs)", 100, 10000, CFG.MaxDistance, function(v)
    CFG.MaxDistance = math.floor(v)
    info.Text = ("радиус: %d studs"):format(CFG.MaxDistance)
end)
sliderSetting("Обновление (мс)", 100, 3000, CFG.UpdateInterval * 1000, function(v)
    CFG.UpdateInterval = math.max(0.1, v / 1000)
end)

section("ПОДСВЕТКА", C.accent)
local colorRow = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.card,
    BorderSizePixel = 0, LayoutOrder = ord, ZIndex = 43,
}, scroll)
round(colorRow, 6); stroke(colorRow, C.border, 1, 0.3)
ord = ord + 1
mk("TextLabel", {
    Size = UDim2.new(1, -100, 1, 0), Position = UDim2.new(0, 12, 0, 0),
    BackgroundTransparency = 1, Text = "Цвет ESP", TextColor3 = C.text,
    Font = Enum.Font.GothamSemibold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 44,
}, colorRow)

local colorPresets = {
    { name = "red", col = Color3.fromRGB(255, 100, 100) },
    { name = "cyan", col = Color3.fromRGB(34, 211, 238) },
    { name = "gold", col = Color3.fromRGB(250, 204, 21) },
    { name = "green", col = Color3.fromRGB(34, 197, 94) },
}

local colorRowBtns = mk("Frame", {
    Size = UDim2.new(0, 84, 0, 24), Position = UDim2.new(1, -92, 0.5, -12),
    BackgroundTransparency = 1, ZIndex = 44,
}, colorRow)
mk("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center,
}, colorRowBtns)

for i, preset in ipairs(colorPresets) do
    local btn = mk("TextButton", {
        Size = UDim2.new(0, 18, 0, 18), BackgroundColor3 = preset.col,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false,
        Active = true, LayoutOrder = i, ZIndex = 45,
    }, colorRowBtns)
    round(btn, 4); stroke(btn, C.border, 1, 0.3)
    btn.MouseButton1Click:Connect(function()
        CFG.HighlightColor = preset.col
        for _, data in pairs(S.activeHighlights) do
            if data.highlight then
                data.highlight.FillColor = preset.col
                data.highlight.OutlineColor = preset.col
            end
            if data.distLbl then data.distLbl.TextColor3 = preset.col end
        end
        pcall(function() toast("цвет: " .. preset.name) end)
    end)
end

section("СОХРАНЁННЫЕ", C.dim)
buttonSetting("🔄 Пересканировать", C.cyan, function()
    removeAllHighlights()
    S.knownWorms = {}
    updateESP()
end)

buttonSetting("🗑 Убрать всю подсветку", C.red, function()
    removeAllHighlights()
end)

-- Простой тост
local toastLbl
local function toast(text)
    if toastLbl then pcall(function() toastLbl:Destroy() end) end
    toastLbl = mk("TextLabel", {
        Size = UDim2.new(0, 200, 0, 30),
        Position = UDim2.new(0.5, -100, 0, 100),
        BackgroundColor3 = C.card, BorderSizePixel = 0,
        Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 12,
        ZIndex = 60,
    }, gui)
    round(toastLbl, 6); stroke(toastLbl, C.accent, 1, 0.3)
    tween(toastLbl, TweenInfo.new(0.2), { BackgroundTransparency = 0.2 })
    task.delay(1.5, function()
        if toastLbl then
            tween(toastLbl, TweenInfo.new(0.3), { BackgroundTransparency = 1, TextTransparency = 1 })
            task.wait(0.35)
            pcall(function() toastLbl:Destroy() end)
        end
    end)
end
_G.__wormToast = toast

-- ═════════ ОБНОВЛЕНИЕ СТАТУСА ═════════
task.spawn(function()
    while gui and gui.Parent do
        task.wait(0.4)
        pcall(function()
            sub.Text = ("червяков: %d"):format(S.wormCount)
            sub.TextColor3 = S.wormCount > 0 and C.green or C.cyan
            info.Text = ("радиус: %d · esc: %d"):format(CFG.MaxDistance, (function()
                local n = 0
                for _ in pairs(S.activeHighlights) do n = n + 1 end
                return n
            end)())
        end)
    end
end)

-- ═════════ УПРАВЛЕНИЕ ═════════
settingsBtn.MouseButton1Click:Connect(function()
    win.Visible = not win.Visible
end)

toggleBtn.MouseButton1Click:Connect(function()
    enabledToggle.Set(not CFG.Enabled)
end)

closeBtn.MouseButton1Click:Connect(function()
    win.Visible = false
end)

-- Хоткей
UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.F7 then
        CFG.Enabled = not CFG.Enabled
        if enabledToggle then enabledToggle.Set(CFG.Enabled) end
    end
    if input.KeyCode == Enum.KeyCode.F8 then
        win.Visible = not win.Visible
    end
end)

-- ═════════ СТАРТ ═════════
task.wait(0.3)
updateESP()

print("[Kaisar WormESP] готов")
print(("[Kaisar WormESP] червяков найдено: %d"):format(S.wormCount))
print("[Kaisar WormESP] F7 = вкл/выкл · F8 = настройки")

end)

if ok then print("[Kaisar WormESP] ✓ OK")
else warn("[Kaisar WormESP] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
