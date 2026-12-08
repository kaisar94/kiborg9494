-- Luau, Roblox executor, client-side
-- Kaisar Panel v18 — Recon in UI, all previous features
print("[Kaisar] BOOT v18")

local ok, err = pcall(function()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local WS = workspace
local L = game:GetService("Lighting")
local TPS = game:GetService("TeleportService")
local HS = game:GetService("HttpService")
local LP = Players.LocalPlayer
local PlayerGui = LP:FindFirstChildOfClass("PlayerGui")
local Mouse = LP:GetMouse()
if not PlayerGui then error("PlayerGui not found") end

for _, o in ipairs(PlayerGui:GetChildren()) do
    if o:IsA("ScreenGui") and (o.Name == "KaisarPanel" or o.Name == "KaisarFarmPro" or o.Name == "KaisarGiant" or o.Name == "KaisarRecon") then
        pcall(function() o:Destroy() end)
    end
end

local C = {
    bg=Color3.fromRGB(10,10,15), card=Color3.fromRGB(22,22,30), card2=Color3.fromRGB(30,30,42),
    hover=Color3.fromRGB(40,40,56), accent=Color3.fromRGB(124,58,237), accent2=Color3.fromRGB(59,130,246),
    green=Color3.fromRGB(16,185,129), red=Color3.fromRGB(239,68,68), gold=Color3.fromRGB(251,191,36),
    cyan=Color3.fromRGB(34,211,238), pink=Color3.fromRGB(236,72,153), orange=Color3.fromRGB(249,115,22),
    text=Color3.fromRGB(228,228,231), dim=Color3.fromRGB(113,113,122),
    border=Color3.fromRGB(45,45,58), borderHi=Color3.fromRGB(80,80,100),
}

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = parent
    return o
end
local function round(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c end
local function stroke(o, col, th)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o
    return s
end
local function pad(o, p)
    local pd = Instance.new("UIPadding")
    pd.PaddingTop = UDim.new(0, p); pd.PaddingBottom = UDim.new(0, p)
    pd.PaddingLeft = UDim.new(0, p); pd.PaddingRight = UDim.new(0, p); pd.Parent = o
end
local function gradient(o, c1, c2)
    local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(c1, c2); g.Rotation = 90; g.Parent = o
    return g
end
local function trunc(s, n) s = tostring(s or ""); if #s > n then return s:sub(1, n-3).."..." end; return s end
local function getHum(plr) plr = plr or LP; local c = plr.Character; if not c then return nil end; return c:FindFirstChildOfClass("Humanoid") end
local function getRoot(plr) plr = plr or LP; local c = plr.Character; if not c then return nil end; return c:FindFirstChild("HumanoidRootPart") end
local function getHeld() local c = LP.Character; if not c then return nil end; for _, o in ipairs(c:GetChildren()) do if o:IsA("Tool") then return o end end end
local function getBP() return LP:FindFirstChildOfClass("Backpack") end
local function randName(p)
    p = p or "P"
    local chars = "abcdefghijklmnopqrstuvwxyz0123456789"
    local r = ""
    for i = 1, math.random(4, 8) do local i2 = math.random(1, #chars); r = r..chars:sub(i2, i2) end
    return p.."_"..r
end
local function objPos(o)
    if o:IsA("BasePart") then return o.Position end
    local p = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
    return p and p.Position
end
local function countTools()
    local bp = getBP(); if not bp then return 0 end
    local n = 0
    for _, c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then n = n + 1 end end
    return n
end

local AntiBan = {Stealth = {on = false, factor = 1, jitter = 0.3}}
function AntiBan.wait()
    if not AntiBan.Stealth.on then return task.wait(0.03) end
    local base = 0.05 * AntiBan.Stealth.factor
    local jit = base * AntiBan.Stealth.jitter * (math.random() * 2 - 1)
    return task.wait(math.max(base + jit, 0.01))
end

-- ═══════════ GUI ═══════════
local gui = Instance.new("ScreenGui")
gui.Name = "KaisarPanel"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global; gui.Parent = PlayerGui

local win = mk("Frame", {
    Size = UDim2.new(0, 960, 0, 760), Position = UDim2.new(0.5, -480, 0.5, -380),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1,
}, gui)
round(win, 14); stroke(win, C.border, 1)

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, ZIndex = 2 }, win)
local logo = mk("Frame", { Size = UDim2.new(0, 28, 0, 28), Position = UDim2.new(0, 16, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logo, 8); gradient(logo, C.accent, C.accent2)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 15, ZIndex = 4 }, logo)
mk("TextLabel", { Size = UDim2.new(0, 500, 0, 28), Position = UDim2.new(0, 56, 0, 12),
    BackgroundTransparency = 1, Text = "Kaisar Panel v18", TextColor3 = C.text,
    Font = Enum.Font.GothamBold, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)
mk("TextLabel", { Size = UDim2.new(0, 750, 0, 14), Position = UDim2.new(0, 56, 0, 32),
    BackgroundTransparency = 1, Text = "recon in UI · farm · giant · steal · combat · всё в одном окне",
    TextColor3 = C.dim, Font = Enum.Font.Gotham, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

local function hBtn(txt, x, hov)
    local b = mk("TextButton", { Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(1, x, 0, 11),
        BackgroundColor3 = C.card, BorderSizePixel = 0, Text = txt, TextColor3 = C.dim,
        Font = Enum.Font.GothamBold, TextSize = 16, AutoButtonColor = false, Active = true, ZIndex = 3 }, header)
    round(b, 8); stroke(b, C.border, 1)
    b.MouseEnter:Connect(function() TweenSvc:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = hov or C.hover, TextColor3 = Color3.new(1,1,1)}):Play() end)
    b.MouseLeave:Connect(function() TweenSvc:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = C.card, TextColor3 = C.dim}):Play() end)
    return b
end
local closeBtn = hBtn("X", -42, C.red)
local minBtn = hBtn("-", -80, C.accent)
local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    TweenSvc:Create(win, TweenInfo.new(0.25), {Size = minimized and UDim2.new(0, 960, 0, 52) or UDim2.new(0, 960, 0, 760)}):Play()
    minBtn.Text = minimized and "O" or "-"
end)
closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)

do
    local drag, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = true; ds = i.Position; sp = win.Position end end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end end)
    UIS.InputChanged:Connect(function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end)
end

local sidebar = mk("Frame", { Size = UDim2.new(0, 155, 1, -68), Position = UDim2.new(0, 12, 0, 60), BackgroundTransparency = 1, ZIndex = 2 }, win)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, sidebar)
local content = mk("Frame", { Size = UDim2.new(1, -185, 1, -68), Position = UDim2.new(0, 173, 0, 60),
    BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 2 }, win)

local Tabs, TabBtns = {}, {}
local function addTab(name, icon, order)
    local btn = mk("TextButton", { Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = C.card,
        BackgroundTransparency = 0.3, BorderSizePixel = 0, Text = "", AutoButtonColor = false,
        Active = true, LayoutOrder = order, ZIndex = 3 }, sidebar)
    round(btn, 6); local st = stroke(btn, C.border, 1)
    mk("TextLabel", { Size = UDim2.new(0, 20, 1, 0), Position = UDim2.new(0, 6, 0, 0),
        BackgroundTransparency = 1, Text = icon, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, ZIndex = 4 }, btn)
    local lbl = mk("TextLabel", { Size = UDim2.new(1, -32, 1, 0), Position = UDim2.new(0, 30, 0, 0),
        BackgroundTransparency = 1, Text = name, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, btn)
    local ind = mk("Frame", { Size = UDim2.new(0, 3, 0.6, 0), Position = UDim2.new(0, 0, 0.2, 0),
        BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 4, Visible = false }, btn)
    round(ind, 2)
    TabBtns[name] = { btn = btn, lbl = lbl, ind = ind, st = st }
    btn.MouseButton1Click:Connect(function()
        for n, f in pairs(Tabs) do f.Visible = (n == name) end
        for n, d in pairs(TabBtns) do
            local a = (n == name)
            d.btn.BackgroundColor3 = a and C.card2 or C.card
            d.btn.BackgroundTransparency = a and 0 or 0.3
            d.st.Color = a and C.borderHi or C.border
            d.lbl.TextColor3 = a and Color3.new(1,1,1) or C.text
            d.ind.Visible = a
        end
    end)
    local scroll = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0),
        ScrollBarThickness = 4, ScrollBarImageColor3 = C.accent, Visible = false, ZIndex = 3 }, content)
    pcall(function() scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    mk("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, scroll)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, scroll)
    Tabs[name] = scroll; return scroll
end

local function section(parent, txt, order)
    local f = mk("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 4 }, parent)
    round(f, 6); stroke(f, C.border, 1)
    mk("Frame", { Size = UDim2.new(0, 3, 0, 12), Position = UDim2.new(0, 8, 0, 7),
        BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, f)
    mk("TextLabel", { Size = UDim2.new(1, -22, 1, 0), Position = UDim2.new(0, 16, 0, 0),
        BackgroundTransparency = 1, Text = txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, f)
end

local function toggle(parent, label, init, cb, order)
    local card = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 4 }, parent)
    round(card, 6); stroke(card, C.border, 1)
    mk("TextLabel", { Size = UDim2.new(1, -80, 1, 0), Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, card)
    local track = mk("Frame", { Size = UDim2.new(0, 38, 0, 18), Position = UDim2.new(1, -46, 0.5, -9),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 5 }, card)
    round(track, 9); local trSt = stroke(track, C.border, 1)
    local knob = mk("Frame", { Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0, 3, 0.5, -6),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 6 }, track)
    round(knob, 6)
    local click = mk("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        Text = "", Active = true, ZIndex = 7 }, card)
    local st = { Value = init or false }
    local function r()
        if st.Value then
            track.BackgroundColor3 = C.green; trSt.Color = C.green
            knob.Position = UDim2.new(1, -15, 0.5, -6); knob.BackgroundColor3 = Color3.new(1,1,1)
        else
            track.BackgroundColor3 = C.card2; trSt.Color = C.border
            knob.Position = UDim2.new(0, 3, 0.5, -6); knob.BackgroundColor3 = C.dim
        end
    end
    r()
    click.MouseButton1Click:Connect(function() st.Value = not st.Value; r(); pcall(cb, st.Value) end)
    return st
end

local function slider(parent, label, minv, maxv, def, cb, order)
    local card = mk("Frame", { Size = UDim2.new(1, 0, 0, 42), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 4 }, parent)
    round(card, 6); stroke(card, C.border, 1)
    mk("TextLabel", { Size = UDim2.new(1, -70, 0, 12), Position = UDim2.new(0, 10, 0, 3),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, card)
    local vlbl = mk("TextLabel", { Size = UDim2.new(0, 56, 0, 12), Position = UDim2.new(1, -66, 0, 3),
        BackgroundTransparency = 1, Text = string.format("%.1f", def), TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, card)
    local track = mk("Frame", { Size = UDim2.new(1, -20, 0, 4), Position = UDim2.new(0, 10, 0, 27),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 5 }, card)
    round(track, 2)
    local fill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.accent,
        BorderSizePixel = 0, ZIndex = 6 }, track)
    round(fill, 2); gradient(fill, C.accent, C.accent2)
    local knob = mk("Frame", { Size = UDim2.new(0, 10, 0, 10), Position = UDim2.new(0, -5, 0.5, -5),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 7 }, track)
    round(knob, 5)
    local db = mk("TextButton", { Size = UDim2.new(1, 14, 1, 16), Position = UDim2.new(0, -7, 0, -6),
        BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 8 }, track)
    local st = { Value = def }
    local function setX(x)
        local pct = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        local val = minv + (maxv - minv) * pct
        st.Value = val
        fill.Size = UDim2.new(pct, 0, 1, 0); knob.Position = UDim2.new(pct, -5, 0.5, -5)
        vlbl.Text = string.format("%.1f", val)
        pcall(cb, val)
    end
    do local pct = (def - minv) / (maxv - minv); fill.Size = UDim2.new(pct, 0, 1, 0); knob.Position = UDim2.new(pct, -5, 0.5, -5) end
    local dg = false
    db.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = true; setX(i.Position.X) end end)
    UIS.InputChanged:Connect(function(i) if dg and i.UserInputType == Enum.UserInputType.MouseMovement then setX(i.Position.X) end end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = false end end)
    return st
end

local function button(parent, label, color, cb, order, height)
    local b = mk("TextButton", { Size = UDim2.new(1, 0, 0, height or 26), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 10, AutoButtonColor = false,
        Active = true, LayoutOrder = order or 0, ZIndex = 5 }, parent)
    round(b, 6); stroke(b, C.border, 1)
    if color then
        local g = mk("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = color,
            BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 4 }, b)
        round(g, 6); gradient(g, color, C.accent2)
        b.TextColor3 = Color3.new(1,1,1)
    end
    b.MouseEnter:Connect(function() TweenSvc:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = C.hover}):Play() end)
    b.MouseLeave:Connect(function() TweenSvc:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = C.card2}):Play() end)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end

local function input(parent, placeholder, init, cb, order)
    local f = mk("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 4 }, parent)
    round(f, 6); stroke(f, C.border, 1)
    local tb = mk("TextBox", { Size = UDim2.new(1, -10, 1, -4), Position = UDim2.new(0, 5, 0, 2),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = init or "",
        PlaceholderText = placeholder or "", PlaceholderColor3 = C.dim, TextColor3 = C.text,
        Font = Enum.Font.Code, TextSize = 10, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, f)
    round(tb, 4); pad(tb, 3)
    local st = { Value = init or "" }
    tb.FocusLost:Connect(function() st.Value = tb.Text; pcall(cb, tb.Text) end)
    return st
end

local function status(parent, order)
    local lbl = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = C.card,
        BorderSizePixel = 0, Text = "Готов", TextColor3 = C.dim, Font = Enum.Font.Code, TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order or 0, ZIndex = 4 }, parent)
    round(lbl, 5); stroke(lbl, C.border, 1); pad(lbl, 4)
    return lbl
end

local nHost = mk("Frame", { Size = UDim2.new(0, 280, 0, 100), Position = UDim2.new(1, -300, 0, 60),
    BackgroundTransparency = 1, ZIndex = 20 }, gui)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, nHost)
local function notify(text, color)
    local c = mk("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, ZIndex = 21 }, nHost)
    round(c, 6); stroke(c, color or C.accent, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1, -14, 1, 0), Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamMedium, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true, ZIndex = 22 }, c)
    task.delay(3, function() if c then c:Destroy() end end)
end

-- ═══════════ STATE ═══════════
local S = {
    Speed={on=false,val=50,conn=nil}, Jump={on=false,val=200,conn=nil},
    Fly={on=false,conn=nil,bv=nil,bg=nil}, Noclip={on=false,conn=nil}, InfJump={on=false,conn=nil},
    Aimbot={on=false,fov=200,smooth=0.2,conn=nil,circle=nil,prediction=0.15},
    KillAura={on=false,range=20}, Wallbang={on=false,origIndex=nil},
    AntiAim={on=false,bg=nil},
    AntiFling={on=false,conn=nil}, AntiTP={on=false,conn=nil,savedPos=nil},
    AntiDeath={on=false,conn=nil}, AntiVoid={on=false,conn=nil}, AntiRagdoll={on=false,conn=nil},
    AntiAFK={on=false,thread=nil}, SpeedHook={on=false,restore=nil},
    ESP={on=false,hl={},boxes={},tracers={},labels={}},
    RapidFire={on=false,thread=nil}, InfAmmo={on=false,thread=nil},
}

-- Combat helpers
local function getClosest(fov, part, predict)
    fov = fov or 200; part = part or "Head"; predict = predict or 0
    local cam = WS.CurrentCamera
    if not cam then return nil end
    local center = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
    local closest, dist = nil, fov
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local t = p.Character:FindFirstChild(part) or p.Character:FindFirstChild("HumanoidRootPart")
            if t then
                local pos = t.Position
                if predict > 0 then pos = pos + t.AssemblyLinearVelocity * predict end
                local s, on = cam:WorldToViewportPoint(pos)
                if on then
                    local d = (Vector2.new(s.X, s.Y) - center).Magnitude
                    if d < dist then closest = {part=t, pos=pos}; dist = d end
                end
            end
        end
    end
    return closest
end
local function findPlayer(name)
    for _, p in ipairs(Players:GetPlayers()) do if p.Name:lower() == name:lower() then return p end end
end
local function tpPlayer(name) local p = findPlayer(name); if not p or not p.Character then return end local tr = p.Character:FindFirstChild("HumanoidRootPart"); local r = getRoot(); if tr and r then r.CFrame = CFrame.new(tr.Position + Vector3.new(0,3,0)); notify("TP "..p.Name, C.green) end end
local function freezePlayer(name) local p = findPlayer(name); if not p or not p.Character then return end local tr = p.Character:FindFirstChild("HumanoidRootPart"); if tr then tr.Anchored = true; task.delay(2, function() if tr and tr.Parent then tr.Anchored = false end end) end end
local function flingPlayer(name) local p = findPlayer(name); if not p or not p.Character then return end local tr = p.Character:FindFirstChild("HumanoidRootPart"); if not tr then return end local bv = Instance.new("BodyAngularVelocity"); bv.AngularVelocity = Vector3.new(1e5,1e5,1e5); bv.MaxTorque = Vector3.new(1e6,1e6,1e6); bv.Parent = tr; task.delay(3, function() pcall(function() bv:Destroy() end) end) end
local function spectate(name) local p = findPlayer(name); if not p or not p.Character then return end local tr = p.Character:FindFirstChild("HumanoidRootPart") or p.Character:FindFirstChild("Head"); if tr then WS.CurrentCamera.CameraSubject = tr end end

-- ESP
local espFolder
local function getEspFolder()
    if espFolder and espFolder.Parent then return espFolder end
    espFolder = Instance.new("Folder"); espFolder.Name = "K_ESP"; espFolder.Parent = gui
    return espFolder
end
local function clearESP()
    for _, d in pairs({S.ESP.hl, S.ESP.boxes, S.ESP.tracers, S.ESP.labels}) do
        for _, o in pairs(d) do pcall(function() o:Destroy() end) end
    end
    S.ESP.hl = {}; S.ESP.boxes = {}; S.ESP.tracers = {}; S.ESP.labels = {}
end
local function createESPFor(p)
    if p == LP or not p.Character or S.ESP.hl[p] then return end
    local hl = Instance.new("Highlight"); hl.FillColor = Color3.fromRGB(255,60,60)
    hl.FillTransparency = 0.6; hl.OutlineColor = Color3.fromRGB(255,0,0)
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; hl.Parent = p.Character
    S.ESP.hl[p] = hl
end
local function espLoop()
    local cam = WS.CurrentCamera
    if not cam then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local head = p.Character:FindFirstChild("Head") or p.Character:FindFirstChild("HumanoidRootPart")
            local hum = p.Character:FindFirstChildOfClass("Humanoid")
            if head and hum then
                if not S.ESP.boxes[p] then
                    local box = Instance.new("Frame"); box.BackgroundTransparency = 1; box.BorderSizePixel = 0
                    box.Parent = getEspFolder()
                    local s = Instance.new("UIStroke"); s.Color = C.red; s.Thickness = 1; s.Parent = box
                    S.ESP.boxes[p] = box
                    local name = Instance.new("TextLabel"); name.BackgroundTransparency = 1
                    name.TextColor3 = C.text; name.Font = Enum.Font.GothamBold; name.TextSize = 11
                    name.Parent = getEspFolder(); S.ESP.labels[p] = name
                    local tr = Instance.new("Frame"); tr.BorderSizePixel = 0
                    tr.BackgroundColor3 = C.red; tr.Parent = getEspFolder()
                    S.ESP.tracers[p] = tr
                end
                local screen, on = cam:WorldToViewportPoint(head.Position)
                local box, lbl, tr = S.ESP.boxes[p], S.ESP.labels[p], S.ESP.tracers[p]
                if on and hum.Health > 0 then
                    local sz = 1400 / math.max(screen.Z, 1)
                    box.Size = UDim2.new(0, sz/12, 0, sz/8)
                    box.Position = UDim2.new(0, screen.X - sz/24, 0, screen.Y - sz/16)
                    box.Visible = true
                    lbl.Size = UDim2.new(0, 200, 0, 16)
                    lbl.Position = UDim2.new(0, screen.X - 100, 0, screen.Y - sz/16 - 18)
                    lbl.Text = p.Name.." ["..math.floor(hum.Health).."]"
                    lbl.Visible = true
                    local mr = getRoot()
                    if mr then
                        local ms, mo = cam:WorldToViewportPoint(mr.Position)
                        if mo then
                            local dx, dy = screen.X - ms.X, screen.Y - ms.Y
                            local d = math.sqrt(dx*dx + dy*dy)
                            tr.Size = UDim2.new(0, d, 0, 1)
                            tr.Position = UDim2.new(0, ms.X, 0, ms.Y)
                            tr.Rotation = math.deg(math.atan2(dy, dx))
                            tr.Visible = true
                        end
                    end
                else
                    box.Visible = false; lbl.Visible = false; tr.Visible = false
                end
            end
        end
    end
end
RunService.RenderStepped:Connect(function() if S.ESP.on then pcall(espLoop) end end)

-- ═══════════ FARM ═══════════
local Farm = {
    Found = {}, Auto = false, Thread = nil, Range = 250,
    MyOnly = true, RipeOnly = true, UsePrompt = true, UseClick = true, UseTouch = true,
    Delay = 0.08, FastMode = false, BurstSize = 5,
    StopWhenFull = true, MaxTools = 250, StopAfterEmpty = 5,
    Total = 0, EmptyCycles = 0, Failed = 0, cacheTime = 0, cacheTTL = 1.0,
    kw = {"apple","orange","banana","carrot","tomato","corn","pumpkin","strawberry","blueberry",
        "watermelon","pineapple","grape","cherry","peach","pear","lemon","lime","mango","coconut",
        "pepper","onion","potato","cabbage","broccoli","wheat","rice","bean","melon","kiwi",
        "cucumber","raspberry","cranberry","fruit","berry","crop","harvest","cane","mushroom","flower","plant"},
}
local function getRealMaxTools()
    local bp = getBP()
    if bp then
        local cap = bp:GetAttribute("Capacity") or bp:GetAttribute("MaxSlots") or bp:GetAttribute("MaxCapacity")
        if type(cap) == "number" and cap > 0 then return cap end
        for _, d in ipairs(bp:GetDescendants()) do
            if d:IsA("IntValue") or d:IsA("NumberValue") then
                local ln = string.lower(d.Name)
                if ln:find("max") or ln:find("cap") or ln:find("slot") then return math.floor(d.Value) end
            end
        end
    end
    return Farm.MaxTools
end
local function isBpFull()
    if not Farm.StopWhenFull then return false, countTools(), getRealMaxTools() end
    local cnt = countTools()
    local mx = getRealMaxTools()
    return cnt >= mx, cnt, mx
end
local function isFruit(o)
    local ln = string.lower(o.Name)
    for _, k in ipairs(Farm.kw) do if string.find(ln, k, 1, true) then return true end end
    for _, d in ipairs(o:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local at = string.lower(d.ActionText or "")
            if at:find("harvest") or at:find("collect") or at:find("pick") or at:find("gather") then return true end
        end
    end
    return false
end
local function isRipe(o)
    local hasPrompt = false
    local enabledPrompt = nil
    local promptText = ""
    for _, d in ipairs(o:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            hasPrompt = true
            promptText = (d.ActionText or ""):lower()
            if d.Enabled then enabledPrompt = true
            elseif enabledPrompt == nil then enabledPrompt = false end
        end
    end
    if hasPrompt then
        if enabledPrompt == false then return false, "prompt_disabled" end
        if promptText:find("plant") or promptText:find("water") or promptText:find("grow") or promptText:find("wait") then
            return false, "prompt_notready"
        end
        return true, "prompt_enabled"
    end
    for _, a in ipairs({"Ripe","IsRipe","Ready","Grown","Mature","Harvestable","CanHarvest"}) do
        local ok2, v = pcall(function() return o:GetAttribute(a) end)
        if ok2 and v ~= nil then
            if type(v) == "boolean" then return v, "attr_"..a end
            if type(v) == "number" then return v >= 1, "attr_num_"..a end
        end
    end
    for _, d in ipairs(o:GetDescendants()) do
        local dnl = string.lower(d.Name)
        if d:IsA("BoolValue") and (dnl:find("ripe") or dnl:find("ready") or dnl:find("grown")) then
            return d.Value, "bool_"..d.Name
        end
        if (d:IsA("NumberValue") or d:IsA("IntValue")) and (dnl:find("growth") or dnl:find("stage") or dnl:find("level")) then
            if d.Value >= 5 then return true, "num_ripe" end
            if d.Value <= 1 then return false, "num_unripe" end
        end
    end
    local ln = string.lower(o.Name)
    for _, k in ipairs({"unripe","seed","sprout","tiny","young","growing","planted"}) do
        if string.find(ln, k, 1, true) then return false, "name_unripe" end
    end
    for _, k in ipairs({"ripe","ready","mature","grown","harvest"}) do
        if string.find(ln, k, 1, true) then return true, "name_ripe" end
    end
    return nil, "unknown"
end
local function isMyGarden(o, myPos)
    local anc = o
    while anc and anc ~= WS do
        local al = string.lower(anc.Name)
        if string.find(al, string.lower(LP.Name), 1, true) then return true end
        if al:find("plot") or al:find("garden") or al:find("base") or al:find("farm") then
            local op = objPos(o)
            if op and myPos and (op - myPos).Magnitude <= Farm.Range then return true end
        end
        anc = anc.Parent
    end
    local op = objPos(o)
    return op and myPos and (op - myPos).Magnitude <= Farm.Range
end
local function scanFarm(force)
    local now = tick()
    if not force and (now - Farm.cacheTime) < Farm.cacheTTL and #Farm.Found > 0 then return Farm.Found end
    Farm.Found = {}
    local r = getRoot(); if not r then return Farm.Found end
    local myPos = r.Position
    local seen = {}
    for _, o in ipairs(WS:GetDescendants()) do
        if (not LP.Character or not o:IsDescendantOf(LP.Character)) and not seen[o] then
            if (o:IsA("Model") or o:IsA("BasePart") or o:IsA("Tool")) and isFruit(o) then
                local pos = objPos(o)
                if pos then
                    local dist = (pos - myPos).Magnitude
                    if dist <= Farm.Range then
                        if not Farm.MyOnly or isMyGarden(o, myPos) then
                            local ripe, reason = isRipe(o)
                            local should
                            if Farm.RipeOnly then should = (ripe == true) else should = true end
                            if should then
                                seen[o] = true
                                table.insert(Farm.Found, {obj=o, pos=pos, dist=dist, name=o.Name, ripe=ripe, reason=reason})
                            end
                        end
                    end
                end
            end
        end
    end
    table.sort(Farm.Found, function(a,b) return a.dist < b.dist end)
    Farm.cacheTime = now
    return Farm.Found
end
local function firePrompt(o)
    local fired = false
    for _, d in ipairs(o:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled then
            pcall(function()
                d:InputHoldBegin()
                if (d.HoldDuration or 0) > 0 then task.wait(d.HoldDuration) end
                d:InputHoldEnd()
            end)
            fired = true
        end
    end
    return fired
end
local function fireClick(o)
    local fired = false
    for _, d in ipairs(o:GetDescendants()) do
        if d:IsA("ClickDetector") and d.Enabled then
            pcall(function() fireclickdetector(d) end)
            fired = true
        end
    end
    return fired
end
local function fireTouch(o)
    local r = getRoot(); if not r then return false end
    local part = o:IsA("BasePart") and o or (o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart"))
    if not part then return false end
    pcall(function()
        firetouchinterest(r, part, 0)
        task.wait(0.02)
        firetouchinterest(r, part, 1)
    end)
    return true
end
local function tryCollect(e)
    if not e or not e.obj or not e.obj.Parent then return false end
    local before = countTools()
    if Farm.UsePrompt then firePrompt(e.obj) end
    if Farm.UseClick then fireClick(e.obj) end
    if Farm.UseTouch then fireTouch(e.obj) end
    task.wait(0.15)
    if countTools() > before then return true end
    if e.obj and e.obj.Parent then
        fireTouch(e.obj)
        task.wait(0.1)
        if countTools() > before then return true end
    end
    return false
end
local function tpAndCollect(e)
    if not e or not e.obj or not e.obj.Parent then return false end
    local r = getRoot(); if not r then return false end
    local pos = objPos(e.obj); if not pos then return false end
    r.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
    task.wait(Farm.FastMode and 0.03 or 0.08)
    return tryCollect(e)
end
local FarmStatus, FarmStopBtn
local function stopFarm(reason)
    Farm.Auto = false
    if Farm.Thread then pcall(task.cancel, Farm.Thread); Farm.Thread = nil end
    if FarmStatus then pcall(function() FarmStatus.Text = "СТОП: "..(reason or "manual"); FarmStatus.TextColor3 = C.red end) end
    if FarmStopBtn then pcall(function() FarmStopBtn.Text = "🛑 СТОП (не активно)"; FarmStopBtn.BackgroundColor3 = C.card2 end) end
end
local function startFarm()
    if Farm.Thread then return end
    Farm.Auto = true
    Farm.Total = 0; Farm.EmptyCycles = 0; Farm.Failed = 0
    if FarmStatus then FarmStatus.Text = "AUTO ON"; FarmStatus.TextColor3 = C.green end
    if FarmStopBtn then FarmStopBtn.Text = "🛑 СТОП (ACTIVE)"; FarmStopBtn.BackgroundColor3 = C.red end
    Farm.Thread = task.spawn(function()
        while Farm.Auto do
            local full, cnt, mx = isBpFull()
            if full then stopFarm(("Рюкзак %d/%d"):format(cnt, mx)); break end
            local found = scanFarm(true)
            if #found == 0 then
                Farm.EmptyCycles = Farm.EmptyCycles + 1
                if FarmStatus then pcall(function() FarmStatus.Text = ("Пусто %d/%d | BP %d/%d"):format(Farm.EmptyCycles, Farm.StopAfterEmpty, cnt, mx); FarmStatus.TextColor3 = C.gold end) end
                if Farm.EmptyCycles >= Farm.StopAfterEmpty then stopFarm("Нет фруктов"); break end
                task.wait(1.5)
            else
                Farm.EmptyCycles = 0
                local collected = 0
                if Farm.FastMode and Farm.BurstSize > 1 then
                    local i = 1
                    while i <= #found and Farm.Auto do
                        local full2 = isBpFull()
                        if full2 then stopFarm("BP полон"); break end
                        local batch = {}
                        local j = i
                        while j <= math.min(i + Farm.BurstSize - 1, #found) do table.insert(batch, found[j]); j = j + 1 end
                        local r = getRoot()
                        if r and batch[1] and batch[1].pos then r.CFrame = CFrame.new(batch[1].pos + Vector3.new(0, 4, 0)); task.wait(0.04) end
                        for _, e in ipairs(batch) do
                            if e.obj and e.obj.Parent then
                                if tryCollect(e) then collected = collected + 1 else Farm.Failed = Farm.Failed + 1 end
                            end
                        end
                        Farm.Total = Farm.Total + collected
                        if FarmStatus then pcall(function() local _, c2, m2 = isBpFull(); FarmStatus.Text = ("Собрано %d | BP %d/%d | fail %d"):format(Farm.Total, c2, m2, Farm.Failed); FarmStatus.TextColor3 = C.green end) end
                        task.wait(Farm.Delay)
                        i = i + Farm.BurstSize
                    end
                else
                    for _, e in ipairs(found) do
                        if not Farm.Auto then break end
                        local full2 = isBpFull()
                        if full2 then stopFarm("BP полон"); break end
                        if e.obj and e.obj.Parent then
                            AntiBan.wait()
                            local ok3
                            if e.dist <= 20 then ok3 = tryCollect(e) else ok3 = tpAndCollect(e) end
                            if ok3 then collected = collected + 1; Farm.Total = Farm.Total + 1
                            else Farm.Failed = Farm.Failed + 1 end
                            if FarmStatus then pcall(function() local _, c2, m2 = isBpFull(); FarmStatus.Text = ("%d/%d | BP %d/%d | fail %d"):format(collected, #found, c2, m2, Farm.Failed); FarmStatus.TextColor3 = C.green end) end
                            task.wait(Farm.Delay)
                        end
                    end
                end
                task.wait(0.3)
            end
        end
    end)
end

-- ═══════════ GIANT PETS ═══════════
local Giant = {Enabled = false, ScaleFactor = 5, MakeRare = true, RenamePrefix = "XXL", Conn = nil, Known = {},
    RareAttrs = {"Rarity","Rare","IsRare","Tier","Rank","Power","Multiplier"}}
local function isPet(obj)
    if not obj then return false end
    local ln = string.lower(obj.Name)
    for _, k in ipairs({"pet","egg","dragon","unicorn","phoenix","slime","cat","dog","bird","fish","monster","animal","creature","beast","mob","chick"}) do
        if string.find(ln, k, 1, true) then return true end
    end
    if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then return true end
    if obj:IsA("Tool") then
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("Model") and d:FindFirstChildOfClass("Humanoid") then return true end
        end
    end
    return false
end
local function scalePet(obj, factor)
    if not obj or factor == 1 then return false, "no factor" end
    local beforeSize = 0
    for _, p in ipairs(obj:GetDescendants()) do if p:IsA("BasePart") then beforeSize = beforeSize + p.Size.X + p.Size.Y + p.Size.Z end end
    local method = "none"
    local hum = obj:FindFirstChildOfClass("Humanoid")
    if not hum and obj:IsA("Tool") then
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("Humanoid") then hum = d; break end
        end
    end
    if hum and hum.ScaleTo then
        local ok2 = pcall(function() hum:ScaleTo(factor) end)
        if ok2 then method = "ScaleTo" end
    end
    if method == "none" then
        for _, p in ipairs(obj:GetDescendants()) do
            if p:IsA("BasePart") then
                pcall(function() p.Size = p.Size * factor end)
                local mesh = p:FindFirstChild("Mesh")
                if mesh and mesh:IsA("SpecialMesh") then pcall(function() mesh.Scale = mesh.Scale * factor end) end
            end
        end
        method = "Size*factor"
    end
    local afterSize = 0
    for _, p in ipairs(obj:GetDescendants()) do if p:IsA("BasePart") then afterSize = afterSize + p.Size.X + p.Size.Y + p.Size.Z end end
    if afterSize <= beforeSize * 1.1 then return false, "no change" end
    return true, method
end
local function makeRare(obj)
    if not obj then return false end
    local changed = false
    for _, attr in ipairs(Giant.RareAttrs) do
        local ok2, v = pcall(function() return obj:GetAttribute(attr) end)
        if ok2 and v ~= nil then
            if type(v) == "number" then pcall(function() obj:SetAttribute(attr, 9999) end); changed = true
            elseif type(v) == "string" then pcall(function() obj:SetAttribute(attr, "LEGENDARY") end); changed = true end
        end
    end
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("NumberValue") or d:IsA("IntValue") then
            local ln = string.lower(d.Name)
            if ln:find("rarity") or ln:find("tier") or ln:find("power") then
                pcall(function() d.Value = 9999 end); changed = true
            end
        elseif d:IsA("StringValue") then
            local ln = string.lower(d.Name)
            if ln:find("rarity") or ln:find("tier") then pcall(function() d.Value = "LEGENDARY" end); changed = true end
        elseif d:IsA("BoolValue") then
            local ln = string.lower(d.Name)
            if ln:find("rare") or ln:find("legend") or ln:find("mythic") then pcall(function() d.Value = true end); changed = true end
        end
    end
    return changed
end
local function processPet(tool)
    if not tool or not tool:IsA("Tool") then return false, "not tool" end
    if Giant.Known[tool] then return false, "known" end
    Giant.Known[tool] = true
    if not isPet(tool) then return false, "not pet" end
    task.wait(0.3)
    local ok2, method = scalePet(tool, Giant.ScaleFactor)
    if Giant.MakeRare then makeRare(tool) end
    if Giant.RenamePrefix and Giant.RenamePrefix ~= "" then
        pcall(function() tool.Name = Giant.RenamePrefix.."_"..randName(tool.Name:sub(1, 3)) end)
    end
    return ok2, method
end
local function startGiantHook()
    if Giant.Conn then return end
    local bp = getBP()
    if bp then
        for _, c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then Giant.Known[c] = true end end
        Giant.Conn = bp.ChildAdded:Connect(function(child)
            if Giant.Enabled and child:IsA("Tool") then task.spawn(function() processPet(child) end) end
        end)
    end
end
local function stopGiantHook() if Giant.Conn then Giant.Conn:Disconnect(); Giant.Conn = nil end end

-- ═══════════ RECON (в UI!) ═══════════
local Recon = {
    logLines = {},
    capturing = false,
    captured = {},
    hookMethod = "none",
    hookOK = false,
    logBox = nil,
}

local function reconLog(msg, color)
    local line = tostring(msg)
    table.insert(Recon.logLines, 1, line)
    if #Recon.logLines > 500 then table.remove(Recon.logLines) end
    if Recon.logBox then
        pcall(function()
            local shown = {}
            for i = 1, math.min(#Recon.logLines, 100) do
                table.insert(shown, Recon.logLines[i])
            end
            Recon.logBox.Text = table.concat(shown, "\n")
        end)
    end
    print("[Recon] " .. line)
end

local function reconClear()
    Recon.logLines = {}
    Recon.captured = {}
    if Recon.logBox then Recon.logBox.Text = "" end
end

local function reconSave()
    local text = table.concat(Recon.logLines, "\n")
    if type(writefile) == "function" then
        local okS, errS = pcall(function() writefile("kaisar_ville_dump.txt", text) end)
        if okS then notify("Сохранено: kaisar_ville_dump.txt ("..#text.." bytes)", C.green)
        else notify("writefile fail: "..tostring(errS), C.red) end
    else
        notify("writefile недоступен", C.red)
    end
end

local function reconScan()
    reconLog("═══ SCAN START ═══")
    -- 1. Remotes
    local remoteCount = 0
    pcall(function()
        for _, obj in ipairs(RS:GetDescendants()) do
            if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
                remoteCount = remoteCount + 1
                reconLog(("[REMOTE] %s | %s"):format(obj.ClassName, obj:GetFullName()))
            end
        end
    end)
    reconLog("Remotes: "..remoteCount)

    -- 2. Workspace top-level
    pcall(function()
        reconLog("═══ WORKSPACE ═══")
        for _, obj in ipairs(WS:GetChildren()) do
            reconLog(("[WS] %s [%s]"):format(obj.Name, obj.ClassName))
        end
    end)

    -- 3. Backpack
    local bpCount = 0
    pcall(function()
        local bp = getBP()
        reconLog("═══ BACKPACK ═══")
        if bp then
            for _, item in ipairs(bp:GetChildren()) do
                if item:IsA("Tool") then
                    bpCount = bpCount + 1
                    reconLog(("[TOOL] %s"):format(item.Name))
                end
            end
        end
    end)
    reconLog("Backpack items: "..bpCount)

    -- 4. Player folders
    pcall(function()
        reconLog("═══ PLAYER FOLDERS ═══")
        for _, obj in ipairs(LP:GetChildren()) do
            if not obj:IsA("Tool") and not obj:IsA("Humanoid") and obj.ClassName ~= "PlayerScripts" and obj.ClassName ~= "PlayerGui" then
                reconLog(("[PLAYER] %s [%s]"):format(obj.Name, obj.ClassName))
            end
        end
    end)

    -- 5. Fruit/Pet scan
    local fruitHits, petHits = 0, 0
    pcall(function()
        reconLog("═══ FRUIT/PET SEARCH ═══")
        for _, obj in ipairs(WS:GetDescendants()) do
            if obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Tool") then
                local ln = string.lower(obj.Name)
                for _, kw in ipairs({"fruit","apple","orange","carrot","seed","plant","harvest","crop"}) do
                    if string.find(ln, kw, 1, true) then
                        fruitHits = fruitHits + 1
                        if fruitHits <= 10 then reconLog("[FRUIT?] "..obj:GetFullName()) end
                        break
                    end
                end
                for _, kw in ipairs({"pet","egg","monster","dragon","chick"}) do
                    if string.find(ln, kw, 1, true) then
                        petHits = petHits + 1
                        if petHits <= 10 then reconLog("[PET?] "..obj:GetFullName()) end
                        break
                    end
                end
            end
        end
    end)
    reconLog(("Fruit-ish: %d | Pet-ish: %d"):format(fruitHits, petHits))
    reconLog("═══ SCAN END ═══")
    notify("Scan done: "..remoteCount.." remotes, "..bpCount.." tools", C.green)
end

local function reconStartCapture()
    if Recon.capturing then notify("Уже пишу...", C.gold); return end
    Recon.captured = {}
    Recon.capturing = true
    reconLog("═══ CAPTURE START ═══")
    task.delay(30, function()
        Recon.capturing = false
        reconLog("═══ CAPTURE END (30s) ═══")
        for i = 1, math.min(#Recon.captured, 100) do
            reconLog(Recon.captured[i])
        end
        notify("Перехват окончен: "..#Recon.captured.." вызовов", C.cyan)
    end)
    notify("Пишу 30 секунд — играй!", C.cyan)
end

local function installHook()
    if Recon.hookOK then return true end
    local hooked = false

    -- Попытка 1: hookmetamethod
    if not hooked and type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
        local ok2, err2 = pcall(function()
            local old
            old = hookmetamethod(game, "__namecall", function(self, ...)
                local m = getnamecallmethod()
                if Recon.capturing and (m == "FireServer" or m == "InvokeServer") then
                    local args = {...}
                    local argStr = ""
                    for i = 1, #args do
                        local v = args[i]
                        if type(v) == "string" then argStr = argStr .. ("%q"):format(v)..", "
                        elseif type(v) == "number" or type(v) == "boolean" then argStr = argStr .. tostring(v)..", "
                        elseif typeof and typeof(v) == "Instance" then argStr = argStr .. v.Name..", "
                        else argStr = argStr .. "<"..type(v)..">, " end
                    end
                    local okN, full = pcall(function() return self:GetFullName() end)
                    table.insert(Recon.captured, ("[%s] %s(%s)"):format(okN and full or "?", m, argStr))
                end
                return old(self, ...)
            end)
        end)
        if ok2 then hooked = true; Recon.hookMethod = "hookmetamethod"; reconLog("[HOOK] hookmetamethod ✓", C.green) end
    end

    -- Попытка 2: getrawmetatable
    if not hooked and type(getrawmetatable) == "function" and type(setreadonly) == "function" then
        local ok2, err2 = pcall(function()
            local mt = getrawmetatable(game)
            setreadonly(mt, false)
            local old = mt.__namecall
            mt.__namecall = function(self, ...)
                local m = type(getnamecallmethod) == "function" and getnamecallmethod() or "?"
                if Recon.capturing and (m == "FireServer" or m == "InvokeServer") then
                    local args = {...}
                    local argStr = ""
                    for i = 1, #args do
                        local v = args[i]
                        if type(v) == "string" then argStr = argStr .. ("%q"):format(v)..", "
                        else argStr = argStr .. tostring(v)..", " end
                    end
                    local okN, full = pcall(function() return self:GetFullName() end)
                    table.insert(Recon.captured, ("[%s] %s(%s)"):format(okN and full or "?", m, argStr))
                end
                return old(self, ...)
            end
            setreadonly(mt, true)
        end)
        if ok2 then hooked = true; Recon.hookMethod = "getrawmetatable"; reconLog("[HOOK] getrawmetatable ✓", C.green) end
    end

    Recon.hookOK = hooked
    if not hooked then reconLog("[HOOK] ✗ ни один метод не сработал", C.red) end
    return hooked
end

-- ═══════════ STEAL ═══════════
local Steal = { Found = {}, Range = 500, Auto = false, Thread = nil,
    kw = {"egg","pet","monster","animal","creature","dragon","unicorn","phoenix","slime"} }
local function isEgg(o) local ln = string.lower(o.Name); for _, k in ipairs(Steal.kw) do if string.find(ln, k, 1, true) then return true end end return false end
local function scanEggs()
    Steal.Found = {}
    local r = getRoot(); if not r then return end
    for _, o in ipairs(WS:GetDescendants()) do
        if (not LP.Character or not o:IsDescendantOf(LP.Character)) and (o:IsA("Model") or o:IsA("Tool") or o:IsA("BasePart")) and isEgg(o) then
            local p = objPos(o)
            if p then table.insert(Steal.Found, {obj=o, pos=p, dist=(r.Position-p).Magnitude, name=o.Name}) end
        end
    end
    table.sort(Steal.Found, function(a,b) return a.dist < b.dist end)
end

-- ═══════════ TABS ═══════════
local Tab = {
    Recon=addTab("Recon","🔍",1),
    AntiBan=addTab("Anti-Ban","🛡",2),
    Farm=addTab("Farm","🌾",3),
    Giant=addTab("Giant","🐾",4),
    Steal=addTab("Steal","🥚",5),
    Players=addTab("Players","P",6),
    Combat=addTab("Combat","⚔",7),
    ESP=addTab("ESP","👁",8),
    Move=addTab("Move","M",9),
    Visual=addTab("Visual","🎨",10),
    Protect=addTab("Protect","🔒",11),
    Mass=addTab("Mass","💥",12),
    Server=addTab("Server","🌐",13),
    Util=addTab("Util","🔧",14),
    Dupe=addTab("Dupe","D",15),
    Data=addTab("Data","📊",16),
}

-- ═══════════════ RECON TAB ═══════════════
section(Tab.Recon, "Разведка игры — всё в этом окне", 1)
button(Tab.Recon, "🔍 Сканировать структуру", C.accent, function()
    reconClear()
    reconScan()
end, 2, 30)
button(Tab.Recon, "📡 Перехват 30 сек (играй активно)", C.cyan, function()
    if not Recon.hookOK then
        local h = installHook()
        if not h then notify("Хук не установился — перехват недоступен", C.red); return end
    end
    reconStartCapture()
end, 3, 30)
button(Tab.Recon, "💾 Сохранить в файл", C.green, function()
    reconSave()
end, 4)
button(Tab.Recon, "🗑 Очистить лог", nil, function()
    reconClear()
    notify("Очищено", C.dim)
end, 5)

section(Tab.Recon, "Live-лог (всё здесь, не в консоли)", 6)
local reconScroll = mk("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 380),
    BackgroundColor3 = C.card, BorderSizePixel = 0,
    CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 4,
    ScrollBarImageColor3 = C.cyan, LayoutOrder = 7, ZIndex = 4,
}, Tab.Recon)
round(reconScroll, 6); stroke(reconScroll, C.border, 1); pad(reconScroll, 6)

Recon.logBox = mk("TextLabel", {
    Size = UDim2.new(1, -8, 0, 400), Position = UDim2.new(0, 4, 0, 4),
    BackgroundTransparency = 1, Text = "Нажми 'Сканировать'",
    TextColor3 = C.text, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, ZIndex = 5,
}, reconScroll)
pcall(function() reconScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)

section(Tab.Recon, "Инфо executor'а", 8)
local execInfo = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = C.card,
    BorderSizePixel = 0, Text = "",
    TextColor3 = C.dim, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, LayoutOrder = 9, ZIndex = 4,
}, Tab.Recon)
round(execInfo, 5); stroke(execInfo, C.border, 1); pad(execInfo, 5)
execInfo.Text = "Executor: "..tostring(identifyexecutor and identifyexecutor() or "?")..
    "\nhookmetamethod: "..tostring(type(hookmetamethod) == "function")..
    "\ngetrawmetatable: "..tostring(type(getrawmetatable) == "function")..
    "\nwritefile: "..tostring(type(writefile) == "function")

-- ставим хук при запуске
task.spawn(function()
    task.wait(1)
    installHook()
end)

-- ═══════════════ ANTIBAN ═══════════════
section(Tab.AntiBan, "Kill Switch", 1)
button(Tab.AntiBan, "🛑 ВСЁ ВЫКЛЮЧИТЬ", C.red, function()
    for _, st in pairs(S) do
        if type(st) == "table" then
            if st.conn then pcall(function() st.conn:Disconnect() end); st.conn = nil end
            if st.thread then pcall(task.cancel, st.thread); st.thread = nil end
            if st.bv then pcall(function() st.bv:Destroy() end); st.bv = nil end
            if st.bg then pcall(function() st.bg:Destroy() end); st.bg = nil end
            if st.on ~= nil then st.on = false end
        end
    end
    pcall(clearESP); stopFarm("kill switch"); stopGiantHook()
    notify("🛑 ВСЁ ВЫКЛ", C.red)
end, 2, 34)
section(Tab.AntiBan, "Stealth", 3)
toggle(Tab.AntiBan, "Stealth ON", false, function(on) AntiBan.Stealth.on = on end, 4)
slider(Tab.AntiBan, "Factor x1-x10", 1, 10, 3, function(v) AntiBan.Stealth.factor = v end, 5)
slider(Tab.AntiBan, "Jitter %", 0, 100, 30, function(v) AntiBan.Stealth.jitter = v/100 end, 6)

-- ═══════════════ FARM ═══════════════
section(Tab.Farm, "Главное", 1)
FarmStopBtn = button(Tab.Farm, "🛑 СТОП (не активно)", C.card2, function() stopFarm("кнопка") end, 2, 34)
FarmStatus = status(Tab.Farm, 3)
section(Tab.Farm, "Настройки", 4)
toggle(Tab.Farm, "Только мой сад", true, function(on) Farm.MyOnly = on; Farm.cacheTime = 0 end, 5)
toggle(Tab.Farm, "Только зрелые", true, function(on) Farm.RipeOnly = on; Farm.cacheTime = 0 end, 6)
toggle(Tab.Farm, "Стоп при полном BP", true, function(on) Farm.StopWhenFull = on end, 7)
slider(Tab.Farm, "Макс Tool", 50, 500, 250, function(v) Farm.MaxTools = math.floor(v) end, 8)
slider(Tab.Farm, "Радиус", 50, 500, 250, function(v) Farm.Range = v; Farm.cacheTime = 0 end, 9)
slider(Tab.Farm, "Стоп пустых циклов", 1, 30, 5, function(v) Farm.StopAfterEmpty = math.floor(v) end, 10)
section(Tab.Farm, "Методы", 11)
toggle(Tab.Farm, "ProximityPrompt", true, function(on) Farm.UsePrompt = on end, 12)
toggle(Tab.Farm, "ClickDetector", true, function(on) Farm.UseClick = on end, 13)
toggle(Tab.Farm, "Touch", true, function(on) Farm.UseTouch = on end, 14)
section(Tab.Farm, "Скорость", 15)
toggle(Tab.Farm, "⚡ FAST BURST", false, function(on) Farm.FastMode = on; Farm.Delay = on and 0.02 or 0.08 end, 16)
slider(Tab.Farm, "Burst size", 1, 20, 5, function(v) Farm.BurstSize = math.floor(v) end, 17)
slider(Tab.Farm, "Delay x100", 1, 30, 2, function(v) Farm.Delay = v/100 end, 18)
section(Tab.Farm, "Действия", 19)
button(Tab.Farm, "🔍 Сканировать", C.accent, function()
    local f = scanFarm(true)
    local ripeN = 0
    for _, e in ipairs(f) do if e.ripe == true then ripeN = ripeN + 1 end end
    FarmStatus.Text = ("Найдено %d / зрелых %d"):format(#f, ripeN)
    FarmStatus.TextColor3 = #f > 0 and C.green or C.gold
end, 20)
button(Tab.Farm, "🌾 Собрать сейчас", C.green, function()
    local f = scanFarm(true)
    if #f == 0 then FarmStatus.Text = "Пусто"; return end
    FarmStatus.Text = "Старт: "..#f; FarmStatus.TextColor3 = C.cyan
    task.spawn(function()
        local c, fail = 0, 0
        for _, e in ipairs(f) do
            local full = isBpFull()
            if full then FarmStatus.Text = "BP полон"; FarmStatus.TextColor3 = C.red; break end
            if e.obj and e.obj.Parent then
                local ok3
                if e.dist <= 20 then ok3 = tryCollect(e) else ok3 = tpAndCollect(e) end
                if ok3 then c = c + 1 else fail = fail + 1 end
                task.wait(Farm.Delay)
            end
        end
        FarmStatus.Text = ("Собрано %d | fail %d"):format(c, fail)
        FarmStatus.TextColor3 = c > 0 and C.green or C.gold
    end)
end, 21)
toggle(Tab.Farm, "🔄 AUTO-COLLECT", false, function(on) if on then startFarm() else stopFarm("toggle") end end, 22)
section(Tab.Farm, "Live", 23)
local farmLive = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = C.card,
    BorderSizePixel = 0, Text = "", TextColor3 = C.text, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, LayoutOrder = 24, ZIndex = 4 }, Tab.Farm)
round(farmLive, 5); stroke(farmLive, C.border, 1); pad(farmLive, 5)
task.spawn(function()
    while farmLive and farmLive.Parent do
        pcall(function()
            farmLive.Text = ("BP: %d/%d\nFarm: %s | собр %d | fail %d"):format(
                countTools(), getRealMaxTools(), Farm.Auto and "ON" or "OFF", Farm.Total, Farm.Failed)
        end)
        task.wait(1)
    end
end)

-- ═══════════════ GIANT ═══════════════
section(Tab.Giant, "Giant Pets", 1)
toggle(Tab.Giant, "Giant Pets ON", false, function(on)
    Giant.Enabled = on
    if on then startGiantHook(); notify("Giant ON", C.pink) else stopGiantHook() end
end, 2)
toggle(Tab.Giant, "Сделать RARE", true, function(on) Giant.MakeRare = on end, 3)
slider(Tab.Giant, "Scale × (2-20)", 2, 20, 5, function(v) Giant.ScaleFactor = v end, 4)
section(Tab.Giant, "Действия", 5)
local giantLog = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 80), BackgroundColor3 = C.card,
    BorderSizePixel = 0, Text = "Жду действий...", TextColor3 = C.dim, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, LayoutOrder = 6, ZIndex = 4 }, Tab.Giant)
round(giantLog, 5); stroke(giantLog, C.border, 1); pad(giantLog, 5)
local giantLines = {}
local function logGiant(msg, col)
    table.insert(giantLines, 1, msg)
    if #giantLines > 8 then table.remove(giantLines) end
    pcall(function() giantLog.Text = table.concat(giantLines, "\n"); giantLog.TextColor3 = col or C.text end)
end
button(Tab.Giant, "🧪 Скалировать ВСЁ в BP", C.pink, function()
    local bp = getBP(); if not bp then return end
    local scaled, failed, skipped = 0, 0, 0
    giantLines = {}
    for _, c in ipairs(bp:GetChildren()) do
        if c:IsA("Tool") then
            if not isPet(c) then skipped = skipped + 1; logGiant("[SKIP] "..c.Name, C.dim)
            else
                local ok2, method = scalePet(c, Giant.ScaleFactor)
                if Giant.MakeRare then makeRare(c) end
                if ok2 then scaled = scaled + 1; logGiant("[OK] "..c.Name.." → "..method, C.green)
                else failed = failed + 1; logGiant("[FAIL] "..c.Name.." — "..method, C.gold) end
            end
        end
    end
    notify(("Scaled %d | fail %d | skip %d"):format(scaled, failed, skipped), scaled > 0 and C.pink or C.gold)
end, 7, 30)
button(Tab.Giant, "🎨 Радужный перекрас", nil, function()
    local bp = getBP(); if not bp then return end
    for _, c in ipairs(bp:GetChildren()) do
        if c:IsA("Tool") and isPet(c) then
            for _, p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") then
                    pcall(function() p.Color = Color3.fromHSV(tick() % 1, 1, 1); p.Material = Enum.Material.Neon end)
                end
            end
        end
    end
    notify("Перекрашено", C.gold)
end, 8)
button(Tab.Giant, "✨ Particles + PointLight", C.cyan, function()
    local bp = getBP(); if not bp then return end
    local n = 0
    for _, c in ipairs(bp:GetChildren()) do
        if c:IsA("Tool") and isPet(c) then
            for _, p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") and not p:FindFirstChild("KGParticles") then
                    local emit = Instance.new("ParticleEmitter")
                    emit.Name = "KGParticles"
                    emit.Texture = "rbxasset://textures/particles/sparkles_main.dds"
                    emit.Rate = 20; emit.Lifetime = NumberRange.new(0.5, 1.5)
                    emit.Speed = NumberRange.new(1, 3)
                    emit.Color = ColorSequence.new(Color3.fromRGB(255,215,0))
                    emit.Parent = p
                    local light = Instance.new("PointLight")
                    light.Brightness = 3; light.Range = 12
                    light.Color = Color3.fromRGB(255,215,0); light.Parent = p
                    n = n + 1
                end
            end
        end
    end
    notify("Добавлено: "..n, C.cyan)
end, 9)

-- ═══════════════ STEAL ═══════════════
section(Tab.Steal, "Сканер яиц в мире", 1)
local stealLbl = status(Tab.Steal, 2)
button(Tab.Steal, "🔍 Сканировать", C.accent, function()
    scanEggs()
    stealLbl.Text = "Найдено: "..#Steal.Found
    stealLbl.TextColor3 = #Steal.Found > 0 and C.green or C.gold
end, 3)
slider(Tab.Steal, "Range", 50, 2000, 500, function(v) Steal.Range = v end, 4)
toggle(Tab.Steal, "🔄 AUTO STEAL", false, function(on)
    Steal.Auto = on
    if on and not Steal.Thread then
        Steal.Thread = task.spawn(function()
            while Steal.Auto do
                scanEggs()
                local done = false
                for _, e in ipairs(Steal.Found) do
                    if e.dist <= Steal.Range and e.obj and e.obj.Parent then
                        AntiBan.wait()
                        local r = getRoot()
                        if r then r.CFrame = CFrame.new(e.pos + Vector3.new(0,3,0)) end
                        task.wait(0.1)
                        tryCollect({obj=e.obj, dist=5})
                        task.wait(0.15)
                        done = true; break
                    end
                end
                if not done then task.wait(1) end
            end
        end)
    elseif not on and Steal.Thread then
        pcall(task.cancel, Steal.Thread); Steal.Thread = nil
    end
end, 5)
button(Tab.Steal, "TP ко всем + Grab", C.cyan, function()
    scanEggs()
    task.spawn(function()
        for i, e in ipairs(Steal.Found) do
            if e.obj and e.obj.Parent then
                AntiBan.wait()
                local r = getRoot()
                if r then r.CFrame = CFrame.new(e.pos + Vector3.new(0,4,0)) end
                task.wait(0.1)
                tryCollect({obj=e.obj, dist=5})
                task.wait(0.1)
            end
        end
    end)
end, 6)

-- ═══════════════ PLAYERS ═══════════════
section(Tab.Players, "Игроки", 1)
local playersLbl = status(Tab.Players, 2)
local pScroll = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 0, 240), BackgroundColor3 = C.card,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = 3, ZIndex = 4 }, Tab.Players)
round(pScroll, 6); stroke(pScroll, C.border, 1); pad(pScroll, 3)
pcall(function() pScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, pScroll)
local function renderPlayers()
    for _, c in ipairs(pScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    local n = 0
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            n = n + 1
            local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = C.card2,
                BorderSizePixel = 0, ZIndex = 5 }, pScroll)
            round(row, 4); stroke(row, C.border, 1)
            mk("TextLabel", { Size = UDim2.new(1, -6, 0, 14), Position = UDim2.new(0, 4, 0, 2),
                BackgroundTransparency = 1, Text = p.Name, TextColor3 = C.text,
                Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, row)
            local bx = 3
            local function ab(lbl, col, cb)
                local b = mk("TextButton", { Size = UDim2.new(0, 50, 0, 16), Position = UDim2.new(0, bx, 0, 22),
                    BackgroundColor3 = col, BorderSizePixel = 0, Text = lbl, TextColor3 = Color3.new(1,1,1),
                    Font = Enum.Font.GothamBold, TextSize = 8, AutoButtonColor = false, Active = true, ZIndex = 6 }, row)
                round(b, 3); b.MouseButton1Click:Connect(function() pcall(cb) end); bx = bx + 52
            end
            ab("TP", C.accent, function() tpPlayer(p.Name) end)
            ab("Spec", C.cyan, function() spectate(p.Name) end)
            ab("Fling", C.orange, function() flingPlayer(p.Name) end)
            ab("Freeze", C.gold, function() freezePlayer(p.Name) end)
        end
    end
    playersLbl.Text = "Игроков: "..n
end
button(Tab.Players, "Refresh", C.accent, renderPlayers, 4)

-- ═══════════════ COMBAT ═══════════════
section(Tab.Combat, "Aimbot", 1)
slider(Tab.Combat, "FOV", 50, 800, 200, function(v) S.Aimbot.fov = v end, 2)
slider(Tab.Combat, "Smooth x100", 1, 100, 20, function(v) S.Aimbot.smooth = v/100 end, 3)
slider(Tab.Combat, "Predict x100", 0, 100, 15, function(v) S.Aimbot.prediction = v/100 end, 4)
toggle(Tab.Combat, "Aimbot ON", false, function(on)
    S.Aimbot.on = on
    if S.Aimbot.conn then S.Aimbot.conn:Disconnect(); S.Aimbot.conn = nil end
    if not on then if S.Aimbot.circle then S.Aimbot.circle.Visible = false end; return end
    if not S.Aimbot.circle then
        local c = Instance.new("Frame"); c.BackgroundTransparency = 1; c.BorderSizePixel = 0; c.ZIndex = 999
        local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(1,0); cr.Parent = c
        local st = Instance.new("UIStroke"); st.Color = C.accent; st.Thickness = 2; st.Transparency = 0.5; st.Parent = c
        c.Parent = gui; S.Aimbot.circle = c
    end
    S.Aimbot.circle.Visible = true
    S.Aimbot.conn = RunService.RenderStepped:Connect(function()
        if not S.Aimbot.on then return end
        S.Aimbot.circle.Size = UDim2.new(0, S.Aimbot.fov*2, 0, S.Aimbot.fov*2)
        S.Aimbot.circle.Position = UDim2.new(0.5, -S.Aimbot.fov, 0.5, -S.Aimbot.fov)
        local t = getClosest(S.Aimbot.fov, "Head", S.Aimbot.prediction)
        if t then
            local cam = WS.CurrentCamera
            cam.CFrame = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, t.pos), S.Aimbot.smooth)
        end
    end)
end, 5)
section(Tab.Combat, "Kill Aura", 6)
slider(Tab.Combat, "Range", 5, 100, 20, function(v) S.KillAura.range = v end, 7)
toggle(Tab.Combat, "Kill Aura", false, function(on)
    S.KillAura.on = on
    if not on then return end
    task.spawn(function()
        while S.KillAura.on do
            AntiBan.wait()
            local r = getRoot()
            if r then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and p.Character then
                        local tr = p.Character:FindFirstChild("HumanoidRootPart")
                        if tr and (tr.Position - r.Position).Magnitude <= S.KillAura.range then
                            pcall(function() firetouchinterest(r, tr, 0); task.wait(0.001); firetouchinterest(r, tr, 1) end)
                            local tool = getHeld(); if tool then pcall(function() tool:Activate() end) end
                        end
                    end
                end
            end
            task.wait(0.1)
        end
    end)
end, 8)

-- ═══════════════ ESP ═══════════════
section(Tab.ESP, "ESP", 1)
toggle(Tab.ESP, "Player ESP", false, function(on)
    S.ESP.on = on
    if not on then clearESP(); return end
    for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then createESPFor(p) end end
end, 2)

-- ═══════════════ MOVE ═══════════════
section(Tab.Move, "Speed / Jump", 1)
slider(Tab.Move, "WalkSpeed", 16, 500, 50, function(v) S.Speed.val = v end, 2)
toggle(Tab.Move, "Speedhack", false, function(on)
    S.Speed.on = on
    if S.Speed.conn then S.Speed.conn:Disconnect(); S.Speed.conn = nil end
    if not on then local h = getHum(); if h then h.WalkSpeed = 16 end; return end
    S.Speed.conn = RunService.Heartbeat:Connect(function()
        local h = getHum(); if h then h.WalkSpeed = S.Speed.val end
    end)
end, 3)
slider(Tab.Move, "JumpPower", 50, 1000, 200, function(v) S.Jump.val = v end, 4)
toggle(Tab.Move, "Jumphack", false, function(on)
    S.Jump.on = on
    if S.Jump.conn then S.Jump.conn:Disconnect(); S.Jump.conn = nil end
    if not on then return end
    S.Jump.conn = RunService.Heartbeat:Connect(function()
        local h = getHum(); if h then h.UseJumpPower = true; h.JumpPower = S.Jump.val end
    end)
end, 5)
section(Tab.Move, "Fly / Noclip / InfJump", 6)
toggle(Tab.Move, "Fly", false, function(on)
    S.Fly.on = on
    local r = getRoot()
    if S.Fly.conn then S.Fly.conn:Disconnect(); S.Fly.conn = nil end
    if S.Fly.bv then pcall(function() S.Fly.bv:Destroy() end); S.Fly.bv = nil end
    if S.Fly.bg then pcall(function() S.Fly.bg:Destroy() end); S.Fly.bg = nil end
    if not on then local h = getHum(); if h then h.PlatformStand = false end; return end
    if not r then return end
    local h = getHum(); if h then h.PlatformStand = true end
    S.Fly.bv = Instance.new("BodyVelocity"); S.Fly.bv.Velocity = Vector3.zero
    S.Fly.bv.MaxForce = Vector3.new(1e6,1e6,1e6); S.Fly.bv.Parent = r
    S.Fly.bg = Instance.new("BodyGyro"); S.Fly.bg.MaxTorque = Vector3.new(1e6,1e6,1e6)
    S.Fly.bg.CFrame = r.CFrame; S.Fly.bg.Parent = r
    local cam = WS.CurrentCamera
    S.Fly.conn = RunService.RenderStepped:Connect(function()
        if not S.Fly.on then return end
        local rr = getRoot(); if not rr then return end
        local dir = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
        if dir.Magnitude > 0 then dir = dir.Unit end
        S.Fly.bv.Velocity = dir * 60; S.Fly.bg.CFrame = cam.CFrame
    end)
end, 7)
toggle(Tab.Move, "Noclip", false, function(on)
    S.Noclip.on = on
    if S.Noclip.conn then S.Noclip.conn:Disconnect(); S.Noclip.conn = nil end
    if not on then return end
    S.Noclip.conn = RunService.Stepped:Connect(function()
        local c = LP.Character; if not c then return end
        for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end end
    end)
end, 8)
toggle(Tab.Move, "Inf Jump", false, function(on)
    S.InfJump.on = on
    if S.InfJump.conn then S.InfJump.conn:Disconnect(); S.InfJump.conn = nil end
    if not on then return end
    S.InfJump.conn = UIS.JumpRequest:Connect(function()
        local h = getHum(); if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end)
end, 9)

-- ═══════════════ VISUAL ═══════════════
section(Tab.Visual, "Lighting", 1)
local fbSaved, fogSaved
toggle(Tab.Visual, "Fullbright", false, function(on)
    if on then
        fbSaved = {B=L.Brightness, A=L.Ambient, OA=L.OutdoorAmbient, GS=L.GlobalShadows}
        L.Brightness = 5; L.Ambient = Color3.fromRGB(255,255,255)
        L.OutdoorAmbient = Color3.fromRGB(255,255,255); L.GlobalShadows = false
    elseif fbSaved then
        L.Brightness = fbSaved.B; L.Ambient = fbSaved.A; L.OutdoorAmbient = fbSaved.OA; L.GlobalShadows = fbSaved.GS
    end
end, 2)
toggle(Tab.Visual, "No Fog", false, function(on)
    if on then fogSaved = {F=L.FogEnd, S=L.FogStart}; L.FogEnd = 1e10; L.FogStart = 1e10
    elseif fogSaved then L.FogEnd = fogSaved.F; L.FogStart = fogSaved.S end
end, 3)
section(Tab.Visual, "Camera", 4)
slider(Tab.Visual, "Camera FOV", 30, 200, 70, function(v) if WS.CurrentCamera then WS.CurrentCamera.FieldOfView = v end end, 5)

-- ═══════════════ PROTECT ═══════════════
section(Tab.Protect, "Anti", 1)
toggle(Tab.Protect, "Anti-Fling", false, function(on)
    S.AntiFling.on = on
    if S.AntiFling.conn then S.AntiFling.conn:Disconnect(); S.AntiFling.conn = nil end
    if not on then return end
    S.AntiFling.conn = RunService.Heartbeat:Connect(function()
        local c = LP.Character; if not c then return end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BodyAngularVelocity") or p:IsA("BodyVelocity") then pcall(function() p:Destroy() end) end
        end
    end)
end, 2)
toggle(Tab.Protect, "Anti-TP", false, function(on)
    S.AntiTP.on = on
    if S.AntiTP.conn then S.AntiTP.conn:Disconnect(); S.AntiTP.conn = nil end
    if not on then return end
    S.AntiTP.savedPos = nil
    S.AntiTP.conn = RunService.Heartbeat:Connect(function()
        local r = getRoot(); if not r then return end
        if not S.AntiTP.savedPos then S.AntiTP.savedPos = r.CFrame
        else
            local d = (r.Position - S.AntiTP.savedPos.Position).Magnitude
            if d > 100 then r.CFrame = S.AntiTP.savedPos
            elseif d < 20 then S.AntiTP.savedPos = r.CFrame end
        end
    end)
end, 3)
toggle(Tab.Protect, "Anti-Death", false, function(on)
    S.AntiDeath.on = on
    if S.AntiDeath.conn then S.AntiDeath.conn:Disconnect(); S.AntiDeath.conn = nil end
    if not on then return end
    S.AntiDeath.conn = RunService.Heartbeat:Connect(function()
        local h = getHum(); if h and h.Health < h.MaxHealth then h.Health = h.MaxHealth end
    end)
end, 4)
toggle(Tab.Protect, "Anti-Ragdoll", false, function(on)
    S.AntiRagdoll.on = on
    if S.AntiRagdoll.conn then S.AntiRagdoll.conn:Disconnect(); S.AntiRagdoll.conn = nil end
    if not on then return end
    S.AntiRagdoll.conn = RunService.Heartbeat:Connect(function()
        local h = getHum()
        if h then
            pcall(function()
                local st = h:GetState()
                if st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.FallingDown then
                    h:ChangeState(Enum.HumanoidStateType.GettingUp)
                end
            end)
        end
    end)
end, 5)
toggle(Tab.Protect, "Anti-Void", false, function(on)
    S.AntiVoid.on = on
    if S.AntiVoid.conn then S.AntiVoid.conn:Disconnect(); S.AntiVoid.conn = nil end
    if not on then return end
    S.AntiVoid.conn = RunService.Heartbeat:Connect(function()
        local r = getRoot(); if r and r.Position.Y < -50 then r.CFrame = CFrame.new(0, 50, 0) end
    end)
end, 6)

-- ═══════════════ MASS ═══════════════
section(Tab.Mass, "Mass", 1)
button(Tab.Mass, "KILL ALL", C.red, function()
    local r = getRoot(); if not r then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local tr = p.Character:FindFirstChild("HumanoidRootPart")
            if tr then pcall(function() AntiBan.wait(); firetouchinterest(r, tr, 0); task.wait(0.01); firetouchinterest(r, tr, 1) end) end
        end
    end
end, 2)
button(Tab.Mass, "FLING ALL", C.orange, function()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then flingPlayer(p.Name); AntiBan.wait() end
    end
end, 3)
button(Tab.Mass, "FREEZE ALL", C.gold, function()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then freezePlayer(p.Name) end
    end
end, 4)

-- ═══════════════ SERVER ═══════════════
section(Tab.Server, "Server", 1)
button(Tab.Server, "Rejoin", C.green, function()
    pcall(function() TPS:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
end, 2)
button(Tab.Server, "Server Hop", C.gold, function()
    local ok2, data = pcall(function() return HS:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?sortOrder=Desc&limit=100")) end)
    if not ok2 or not data or not data.data then return end
    local list = {}
    for _, s in ipairs(data.data) do if s.id ~= game.JobId and s.playing < s.maxPlayers then table.insert(list, s.id) end end
    if #list > 0 then pcall(function() TPS:TeleportToPlaceInstance(game.PlaceId, list[math.random(1,#list)], LP) end) end
end, 3)

-- ═══════════════ UTIL ═══════════════
section(Tab.Util, "Util", 1)
toggle(Tab.Util, "Anti-AFK", false, function(on)
    S.AntiAFK.on = on
    if S.AntiAFK.thread then pcall(task.cancel, S.AntiAFK.thread); S.AntiAFK.thread = nil end
    if not on then return end
    S.AntiAFK.thread = task.spawn(function()
        while S.AntiAFK.on do
            task.wait(60)
            pcall(function() if VirtualUser then VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new(0,0)) end end)
        end
    end)
end, 2)
toggle(Tab.Util, "Freeze self", false, function(on)
    local r = getRoot(); if r then r.Anchored = on end
end, 3)
local invisSaved = {}
toggle(Tab.Util, "Invisible", false, function(on)
    local c = LP.Character; if not c then return end
    if on then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") or p:IsA("Decal") or p:IsA("Texture") then
                invisSaved[p] = p.Transparency; pcall(function() p.Transparency = 1 end)
            end
        end
    else
        for p, t in pairs(invisSaved) do if p and p.Parent then pcall(function() p.Transparency = t end) end end
        invisSaved = {}
    end
end, 4)

-- ═══════════════ DUPE ═══════════════
section(Tab.Dupe, "Dupe", 1)
local dupeName = input(Tab.Dupe, "Имя клона (пусто = рандом)", "", function() end, 2)
local function cloneHeld(dest)
    local h = getHeld(); if not h then notify("В руке пусто", C.gold); return end
    local target = dest == "backpack" and getBP() or LP.Character
    if not target then return end
    local ok2, cl = pcall(function() return h:Clone() end)
    if ok2 and cl then
        cl.Name = dupeName.Value ~= "" and dupeName.Value or randName(h.Name)
        cl.Parent = target
        notify("Клон: "..cl.Name, C.green)
    end
end
button(Tab.Dupe, "Дюп в Backpack", C.accent, function() cloneHeld("backpack") end, 3)
button(Tab.Dupe, "Дюп в Character", C.accent, function() cloneHeld("character") end, 4)
button(Tab.Dupe, "Клонировать ВСЁ из BP", nil, function()
    local bp = getBP(); if not bp then return end
    local n = 0
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") then
            local ok2, cl = pcall(function() return t:Clone() end)
            if ok2 and cl then cl.Name = randName(t.Name); cl.Parent = bp; n = n + 1 end
        end
    end
    notify("Клонировано: "..n, C.green)
end, 5)

-- ═══════════════ DATA ═══════════════
local DM = { Entries = {} }
local function collectAll()
    local ents = {}
    local function push(inst, prop, getter, setter, t)
        if inst == gui or (inst.IsDescendantOf and inst:IsDescendantOf(gui)) then return end
        if not pcall(getter) then return end
        local h = "?"
        pcall(function() h = inst:GetFullName().."."..prop end)
        table.insert(ents, {inst=inst, prop=prop, getter=getter, setter=setter, t=t, hash=h})
    end
    for _, root in ipairs({WS, RS, LP}) do
        local ok2, desc = pcall(function() return root:GetDescendants() end)
        if ok2 and desc then
            for _, o in ipairs(desc) do
                if o:IsA("ValueBase") then
                    local t = "string"
                    if o:IsA("IntValue") or o:IsA("NumberValue") then t = "number"
                    elseif o:IsA("BoolValue") then t = "bool" end
                    push(o, "Value", function() return o.Value end,
                        function(v)
                            if t == "number" then o.Value = tonumber(v) or 0
                            elseif t == "bool" then o.Value = (tostring(v):lower()=="true")
                            else o.Value = tostring(v) end
                        end, t)
                end
            end
        end
    end
    return ents
end
section(Tab.Data, "Data", 1)
local dmRow = mk("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = C.card,
    BorderSizePixel = 0, LayoutOrder = 2, ZIndex = 4 }, Tab.Data)
round(dmRow, 6); stroke(dmRow, C.border, 1)
local dmSearch = mk("TextBox", { Size = UDim2.new(1, -80, 0, 22), Position = UDim2.new(0, 4, 0.5, -11),
    BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = "", PlaceholderText = "поиск...",
    PlaceholderColor3 = C.dim, TextColor3 = C.text, Font = Enum.Font.Code, TextSize = 10,
    ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, dmRow)
round(dmSearch, 4); pad(dmSearch, 3)
local dmScanBtn = mk("TextButton", { Size = UDim2.new(0, 72, 0, 22), Position = UDim2.new(1, -76, 0.5, -11),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "Scan All", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 5 }, dmRow)
round(dmScanBtn, 4)
local dmScroll = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 0, 460), BackgroundColor3 = C.card,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = 3, ZIndex = 4 }, Tab.Data)
round(dmScroll, 6); stroke(dmScroll, C.border, 1); pad(dmScroll, 4)
pcall(function() dmScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, dmScroll)
local function renderDM()
    for _, c in ipairs(dmScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    local f = string.lower(dmSearch.Text or "")
    local cnt = 0
    for _, e in ipairs(DM.Entries) do
        if f == "" or string.find(string.lower(e.hash), f, 1, true) then
            cnt = cnt + 1
            if cnt > 300 then break end
            local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = C.card2,
                BorderSizePixel = 0, ZIndex = 5 }, dmScroll)
            round(row, 4); stroke(row, C.border, 1)
            local h = e.hash; if #h > 30 then h = "…"..h:sub(#h-27) end
            mk("TextLabel", { Size = UDim2.new(0.55, 0, 1, 0), Position = UDim2.new(0, 4, 0, 0),
                BackgroundTransparency = 1, Text = h, TextColor3 = C.dim,
                Font = Enum.Font.Code, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, row)
            local vb = mk("TextBox", { Size = UDim2.new(0, 90, 0, 18), Position = UDim2.new(1, -94, 0.5, -9),
                BackgroundColor3 = C.bg, BorderSizePixel = 0, Text = trunc(tostring(e.getter()), 12),
                TextColor3 = C.gold, Font = Enum.Font.Code, TextSize = 9,
                ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 }, row)
            round(vb, 3); pad(vb, 2)
            vb.FocusLost:Connect(function()
                pcall(e.setter, vb.Text); pcall(function() vb.Text = trunc(tostring(e.getter()), 12) end)
            end)
        end
    end
end
dmScanBtn.MouseButton1Click:Connect(function()
    DM.Entries = collectAll(); renderDM(); notify("Scan: "..#DM.Entries, C.green)
end)
dmSearch:GetPropertyChangedSignal("Text"):Connect(renderDM)

-- activate first
for n, f in pairs(Tabs) do f.Visible = (n == "Recon") end
for n, d in pairs(TabBtns) do
    local a = (n == "Recon")
    d.btn.BackgroundColor3 = a and C.card2 or C.card
    d.btn.BackgroundTransparency = a and 0 or 0.3
    d.st.Color = a and C.borderHi or C.border
    d.ind.Visible = a
end
renderPlayers()

notify("Kaisar Panel v18 загружен", C.accent)
task.delay(0.5, function() notify("Recon — первая вкладка. Сканируй!", C.cyan) end)

print("[Kaisar] BOOT COMPLETE v18")

end)

if ok then
    print("═══════════════════════════════════════════════")
    print("[Kaisar] SUCCESS v18 — Recon в UI, не в консоли")
    print("═══════════════════════════════════════════════")
else
    warn("═══════════════════════════════════════════════")
    warn("[Kaisar] FATAL: "..tostring(err))
    if debug and debug.traceback then warn(debug.traceback()) end
    warn("═══════════════════════════════════════════════")
end
