-- Luau, Roblox executor, client-side
-- Kaisar AutoBuy v8 — БЕЗ взаимодействия с игроком, статический скан + fireprompt

print("[Kaisar AutoBuy v8] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local RS = game:GetService("ReplicatedStorage")
local WS = workspace
local LP = Players.LocalPlayer

local VU = nil; do local o,s = pcall(function() return game:GetService("VirtualUser") end); if o and s then VU = s end end
local vu_ok = false
if VU then vu_ok = pcall(function() VU:CaptureController() end) end

local API = {
    fireclickdetector = type(fireclickdetector) == "function",
    fireproximityprompt = type(fireproximityprompt) == "function",
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
}

local function _clamp(v,mn,mx) if v<mn then return mn end if v>mx then return mx end return v end

-- ═════════ Поиск цены в объекте ═════════
local PRICE_ATTRS = {"Price","Cost","Value","Amount","price","cost","gold","Gold","Coins","Gems","Money"}
local PRICE_NAME_HINTS = {"price","cost","value","amount","gold","coins","money","стоим","цена"}

local function parsePriceFromText(txt)
    if type(txt) ~= "string" or txt == "" then return nil end
    local dollar = string.match(txt, "%$(%d[%d,]*)")
    if dollar then return tonumber(string.gsub(dollar, ",", "")) end
    local num = string.match(txt, "^%s*(%d[%d,]*)%s*$")
    if num then return tonumber(string.gsub(num, ",", "")) end
    local num2 = string.match(txt, "(%d[%d,]*)%s*%$")
    if num2 then return tonumber(string.gsub(num2, ",", "")) end
    local num3 = string.match(txt, "(%d[%d,]*)")
    local low = string.lower(txt)
    if num3 and (string.find(low, "price") or string.find(low, "cost") or string.find(low, "цена") or string.find(low, "gold") or string.find(low, "coins")) then
        return tonumber(string.gsub(num3, ",", ""))
    end
    return nil
end

local function findPriceInObject(obj)
    -- 1. Атрибуты
    for _,attr in ipairs(PRICE_ATTRS) do
        local ok2, v = pcall(function() return obj:GetAttribute(attr) end)
        if ok2 and v ~= nil then
            local n = tonumber(v)
            if n then return n, attr end
        end
    end
    -- 2. Дочерние NumberValue / IntValue / StringValue
    local ok3, kids = pcall(function() return obj:GetChildren() end)
    if ok3 and kids then
        for _,c in ipairs(kids) do
            if c:IsA("NumberValue") or c:IsA("IntValue") then
                local nm = c.Name:lower()
                for _,hint in ipairs(PRICE_NAME_HINTS) do
                    if string.find(nm, hint, 1, true) then
                        return tonumber(c.Value), c.Name
                    end
                end
            elseif c:IsA("StringValue") then
                local p = parsePriceFromText(c.Value or "")
                if p then return p, c.Name end
            end
        end
    end
    -- 3. TextLabel внутри (ближайший)
    local ok4, desc = pcall(function() return obj:GetDescendants() end)
    if ok4 and desc then
        for _,d in ipairs(desc) do
            if d:IsA("TextLabel") and d.Text and d.Text ~= "" and #d.Text < 60 then
                local low = string.lower(d.Name or "")
                local isPriceLabel = false
                for _,hint in ipairs(PRICE_NAME_HINTS) do
                    if string.find(low, hint, 1, true) then isPriceLabel = true; break end
                end
                if isPriceLabel or string.find(d.Text, "$", 1, true) then
                    local p = parsePriceFromText(d.Text)
                    if p then return p, d.Name end
                end
            end
        end
        -- 4. Любой TextLabel с цифрой
        for _,d in ipairs(desc) do
            if d:IsA("TextLabel") and d.Text and d.Text ~= "" then
                local p = parsePriceFromText(d.Text)
                if p and #d.Text < 20 then return p, d.Name end
            end
        end
    end
    return nil, nil
end

-- ═════════ Определение "товар ли это" ═════════
local function looksLikeProduct(o)
    if not o then return false end
    -- 1. ProximityPrompt с ценой в атрибутах/дочерних
    if o:IsA("ProximityPrompt") then
        if not o.Enabled then return false end
        local parent = o.Parent
        if not parent then return false end
        local price = findPriceInObject(parent)
        return price ~= nil, price
    end
    -- 2. Объект с атрибутом Price (без prompt)
    if o:IsA("Model") or o:IsA("BasePart") then
        local price, attrName = findPriceInObject(o)
        if price then return true, price end
    end
    return false
end

-- ═════════ Имя товара ═════════
local function extractName(o)
    if o:IsA("ProximityPrompt") then
        if o.ObjectText and o.ObjectText ~= "" and #o.ObjectText < 60 then
            return o.ObjectText
        end
        local p = o.Parent
        if p and p.Name and p.Name ~= "" then return p.Name end
    end
    return o.Name or "?"
end

-- ═════════ Скан статики ═════════
local function scanStatic(onProgress)
    local t0 = tick()
    local items = {}
    local seen = {}

    local function processObj(o)
        if not o or o == WS then return end
        local isProduct, price = looksLikeProduct(o)
        if not isProduct then return end
        local parent = o:IsA("ProximityPrompt") and o.Parent or o
        if not parent then return end

        local name = extractName(o)
        if not name or name == "" then return end

        -- Уникальность по имени + цена + позиция
        local pos = nil
        pcall(function()
            if parent:IsA("BasePart") then pos = parent.Position
            elseif parent:IsA("Model") then
                local pp = parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart")
                if pp then pos = pp.Position end
            end
        end)
        local posKey = pos and string.format("%d_%d_%d", math.floor(pos.X), math.floor(pos.Y), math.floor(pos.Z)) or "0"
        local idKey = "static|"..name.."|"..tostring(price).."|"..posKey
        if seen[idKey] then return end
        seen[idKey] = true

        local promptObj = nil
        if o:IsA("ProximityPrompt") then
            promptObj = o
        else
            promptObj = parent:FindFirstChildWhichIsA("ProximityPrompt", true)
        end

        table.insert(items, {
            id = idKey,
            name = name,
            price = price,
            prompt = promptObj,
            obj = parent,
            source = o:IsA("ProximityPrompt") and "prompt" or "attr",
            path = parent:GetFullName(),
        })
    end

    -- WORKSPACE
    local okW, descW = pcall(function() return WS:GetDescendants() end)
    if okW and descW then
        local total = #descW
        for i,o in ipairs(descW) do
            pcall(processObj, o)
            if i % 2000 == 0 and onProgress then pcall(onProgress, i, total, "workspace") end
        end
    end

    -- ReplicatedStorage
    local okR, descR = pcall(function() return RS:GetDescendants() end)
    if okR and descR then
        local total = #descR
        for i,o in ipairs(descR) do
            pcall(processObj, o)
            if i % 1000 == 0 and onProgress then pcall(onProgress, i, total, "ReplicatedStorage") end
        end
    end

    -- PlayerGui (уже открытые UI)
    local okG, descG = pcall(function() return game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui"):GetDescendants() end)
    if okG and descG then
        for _,o in ipairs(descG) do
            pcall(processObj, o)
        end
    end

    return items, tick() - t0
end

-- ═════════ UI / ЛОГ ═════════
local C = {
    bg=Color3.fromRGB(10,10,14), bgDeep=Color3.fromRGB(6,6,10), card=Color3.fromRGB(20,20,28),
    card2=Color3.fromRGB(28,28,40),
    accent=Color3.fromRGB(168,85,247), accent2=Color3.fromRGB(99,102,241), neon=Color3.fromRGB(217,70,239),
    cyan=Color3.fromRGB(34,211,238), green=Color3.fromRGB(34,197,94), red=Color3.fromRGB(239,68,68),
    gold=Color3.fromRGB(250,204,21), orange=Color3.fromRGB(251,146,60),
    text=Color3.fromRGB(240,240,248), text2=Color3.fromRGB(180,180,200),
    dim=Color3.fromRGB(120,120,140), border=Color3.fromRGB(48,48,68), border2=Color3.fromRGB(64,64,92),
}

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k,v in pairs(props) do pcall(function() o[k]=v end) end
    o.Parent = parent
    return o
end
local function round(o,r) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r or 8); c.Parent=o; return c end
local function stroke(o,col,th,tr)
    local s=Instance.new("UIStroke"); s.Color=col or C.border; s.Thickness=th or 1
    s.Transparency=tr or 0
    pcall(function() s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border end)
    s.Parent=o; return s
end
local function pad(o,p)
    local pd=Instance.new("UIPadding")
    pd.PaddingLeft=UDim.new(0,p); pd.PaddingRight=UDim.new(0,p)
    pd.PaddingTop=UDim.new(0,p); pd.PaddingBottom=UDim.new(0,p); pd.Parent=o
end
local function gradTri(o,c1,c2,c3,rot)
    local g=Instance.new("UIGradient")
    g.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,c1),ColorSequenceKeypoint.new(0.5,c2),ColorSequenceKeypoint.new(1,c3)})
    g.Rotation=rot or 90; g.Parent=o; return g
end
local function tween(o,ti,props) local t=TweenSvc:Create(o,ti,props); t:Play(); return t end

local function countBP()
    local n=0; local bp=LP:FindFirstChildOfClass("Backpack")
    if bp then for _,c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then n=n+1 end end end
    return n
end
local function countHand()
    local n=0; local ch=LP.Character
    if ch then for _,c in ipairs(ch:GetChildren()) do if c:IsA("Tool") then n=n+1 end end end
    return n
end
local function sound(id)
    pcall(function()
        local s=Instance.new("Sound"); s.SoundId="rbxassetid://"..id
        s.Volume=0.22; s.Parent=SoundSvc; s:Play()
        task.delay(3, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967, fail=4612375236 }

-- State
local S = {
    Items = {},         -- [id] = item
    Selected = {},
    Search = "",
    SortBy = "price",
    AutoBuyInterval = 0.3,
    AutoThread = nil,
    AntiAFK = true,
    AFKThread = nil,
    AntiAFKMicro = 8,
    AFKStats = {actions=0, lastAction="-"},
    TotalBuyAttempts = 0,
    TotalBuySuccess = 0,
    TotalBuyFail = 0,
    LastBuyName = "-",
    LastBuyStatus = "",
    ScanStats = {items=0, time=0},
}

local CFG = "kaisar_autobuy_v8.json"
local function loadCfg()
    if not API.readfile then return end
    local ok2,d = pcall(function() return readfile(CFG) end)
    if not ok2 or not d or d=="" then return end
    local ok3,c = pcall(function() return HttpSvc:JSONDecode(d) end)
    if ok3 and type(c)=="table" then
        if tonumber(c.AutoBuyInterval) then S.AutoBuyInterval = tonumber(c.AutoBuyInterval) end
        if c.AntiAFK ~= nil then S.AntiAFK = c.AntiAFK ~= false end
        if tonumber(c.AntiAFKMicro) then S.AntiAFKMicro = tonumber(c.AntiAFKMicro) end
        if c.SortBy then S.SortBy = c.SortBy end
        if type(c.Selected)=="table" then
            for k,v in pairs(c.Selected) do if v then S.Selected[k] = true end end
        end
    end
end
local function saveCfg()
    if not API.writefile then return end
    local sel = {}
    for k,v in pairs(S.Selected) do if v then sel[k]=true end end
    pcall(function() writefile(CFG, HttpSvc:JSONEncode({
        AutoBuyInterval = S.AutoBuyInterval,
        AntiAFK = S.AntiAFK,
        AntiAFKMicro = S.AntiAFKMicro,
        SortBy = S.SortBy,
        Selected = sel,
    })) end)
end
loadCfg()

local PG = nil
do
    local t0 = tick()
    while tick() - t0 < 15 do
        local ok2, p = pcall(function() return LP:FindFirstChildOfClass("PlayerGui") end)
        if ok2 and p then PG = p; break end
        task.wait(0.1)
    end
end
if not PG then warn("[AutoBuy] нет PlayerGui"); return end

for _,o in ipairs(PG:GetChildren()) do
    if o:IsA("ScreenGui") and string.find(o.Name, "KaisarAutoBuy", 1, true) then
        pcall(function() o:Destroy() end)
    end
end

local logLines, logLbl = {}, nil
local function log(msg, color)
    table.insert(logLines, 1, {text=tostring(msg), color=color or C.text2})
    if #logLines > 60 then table.remove(logLines) end
    if logLbl then
        pcall(function()
            local arr = {}
            for i=1,math.min(14,#logLines) do
                local l = logLines[i]
                table.insert(arr, ('<font color="#%s">%s</font>'):format(l.color:ToHex(), l.text))
            end
            logLbl.Text = table.concat(arr, "\n")
        end)
    end
    print("[AutoBuy] "..tostring(msg))
end

-- ═════════ ПОКУПКА — БЕЗ ТП ═════════
local function buyOne(item)
    if not item then return false, "no-item" end
    local beforeBP = countBP()
    local beforeHand = countHand()

    -- Основной способ: fireproximityprompt (работает на любом расстоянии)
    if item.prompt and item.prompt.Parent and item.prompt.Enabled and API.fireproximityprompt then
        pcall(function() fireproximityprompt(item.prompt) end)
    end

    task.wait(0.2)

    -- Проверка
    local afterBP = countBP()
    local afterHand = countHand()
    if afterBP > beforeBP then return true, "backpack+"..(afterBP-beforeBP) end
    if afterHand > beforeHand then return true, "hand+"..(afterHand-beforeHand) end

    -- Если prompt с HoldDuration
    if item.prompt and item.prompt.Parent and item.prompt.Enabled then
        local hd = item.prompt.HoldDuration or 0
        if hd > 0.1 then
            pcall(function() item.prompt:InputHoldBegin() end)
            task.wait(math.min(hd + 0.1, 2))
            pcall(function() item.prompt:InputHoldEnd() end)
            task.wait(0.2)
            local bp2 = countBP()
            local hand2 = countHand()
            if bp2 > beforeBP then return true, "hold-bp+"..(bp2-beforeBP) end
            if hand2 > beforeHand then return true, "hold-hand+"..(hand2-beforeHand) end
        end
    end

    return false, "no-change"
end

local function startAutoBuy()
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    local queue = {}
    for id,v in pairs(S.Selected) do
        if v and S.Items[id] then table.insert(queue, S.Items[id]) end
    end
    if #queue == 0 then
        log("нет выбранных товаров", C.gold)
        return false
    end
    table.sort(queue, function(a, b)
        local pa = a.price or math.huge
        local pb = b.price or math.huge
        return pa < pb
    end)
    log(("=== АВТОБАЙ: %d товаров ==="):format(#queue), C.green)
    S.AutoThread = task.spawn(function()
        local total = #queue
        for i,item in ipairs(queue) do
            if not S.AutoThread then return end
            S.TotalBuyAttempts = S.TotalBuyAttempts + 1
            S.LastBuyName = item.name
            local okB, why = buyOne(item)
            if okB then
                S.TotalBuySuccess = S.TotalBuySuccess + 1
                S.LastBuyStatus = "OK "..tostring(why)
                log(("✓ [%d/%d] %s (%s) — %s"):format(
                    i, total, item.name,
                    item.price and (tostring(item.price).."g") or "?",
                    tostring(why)), C.green)
                sound(SFX.ok)
                S.Selected[item.id] = nil
            else
                S.TotalBuyFail = S.TotalBuyFail + 1
                S.LastBuyStatus = "FAIL "..tostring(why)
                log(("✗ [%d/%d] %s — %s"):format(i, total, item.name, tostring(why)), C.red)
            end
            task.wait(S.AutoBuyInterval)
        end
        log(("=== АВТОБАЙ: %d OK / %d FAIL ==="):format(S.TotalBuySuccess, S.TotalBuyFail), C.accent)
        saveCfg()
        S.AutoThread = nil
    end)
    return true
end

local function stopAutoBuy()
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    log("автобай остановлен", C.gold)
end

-- Анти-АФК
local afkActions = {
    move = function()
        local h=LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if not h then return false end
        local d=Vector3.new(math.random(-10,10)/10,0,math.random(-10,10)/10)
        if d.Magnitude<0.1 then d=Vector3.new(1,0,0) end
        local ok2 = pcall(function() h:Move(d.Unit*5, false) end)
        task.wait(0.1)
        pcall(function() h:Move(Vector3.zero, false) end)
        return ok2
    end,
    jump = function()
        local h=LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if not h then return false end
        return pcall(function() h.Jump=true; h:ChangeState(Enum.HumanoidStateType.Jumping) end)
    end,
    vu_capture = function()
        if not VU or not vu_ok then return false end
        return pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new(0,0)) end)
    end,
}
local afkQ = {"move","vu_capture","jump","move","vu_capture"}
local afkIdx = 1
local function runAFK()
    local n = afkQ[afkIdx]
    afkIdx = afkIdx + 1
    if afkIdx > #afkQ then afkIdx = 1 end
    local fn = afkActions[n]
    if not fn then return false end
    local ok2 = fn()
    S.AFKStats.actions = S.AFKStats.actions + 1
    S.AFKStats.lastAction = n
    return ok2
end
local function startAFK()
    if S.AFKThread then pcall(task.cancel, S.AFKThread); S.AFKThread = nil end
    S.AntiAFK = true
    S.AFKThread = task.spawn(function()
        while S.AntiAFK do
            task.wait(S.AntiAFKMicro)
            if not S.AntiAFK then break end
            pcall(runAFK)
        end
    end)
end
local function stopAFK()
    S.AntiAFK = false
    if S.AFKThread then pcall(task.cancel, S.AFKThread); S.AFKThread = nil end
end

-- ═════════ UI ═════════
local gui = Instance.new("ScreenGui")
gui.Name = "KaisarAutoBuyV8"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
pcall(function() gui.ZIndexBehavior = Enum.ZIndexBehavior.Global end)
pcall(function() gui.IgnoreGuiInset = true end)
gui.Parent = PG

local WIN_W, WIN_H = 580, 780
local win = mk("Frame", { Size = UDim2.new(0,WIN_W,0,WIN_H),
    Position = UDim2.new(0.5,-WIN_W/2,0.5,-WIN_H/2),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1 }, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)

local header = mk("Frame", { Size = UDim2.new(1,0,0,56), BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 16)
local accentBar = mk("Frame", { Size = UDim2.new(1,-4,0,3), Position = UDim2.new(0,2,0,0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.cyan, 0)

local logoF = mk("Frame", { Size = UDim2.new(0,36,0,36), Position = UDim2.new(0,12,0,10),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 10); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 20, ZIndex = 4 }, logoF)
mk("TextLabel", { Size = UDim2.new(0,400,0,20), Position = UDim2.new(0,58,0,8),
    BackgroundTransparency = 1, Text = "AUTO BUY · STATIC SCAN", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)
local verBadge = mk("TextLabel", { Size = UDim2.new(0,40,0,14), Position = UDim2.new(0,190,0,12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v8",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, header)
round(verBadge, 4)

local function mkHeaderBtn(text, x, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(0,26,0,26), Position = UDim2.new(1,x,0.5,-13),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false, Active = true, ZIndex = 4 }, header)
    round(b, 7); stroke(b, C.border, 1)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end
mkHeaderBtn("X", -30, C.red, function()
    saveCfg(); stopAutoBuy(); stopAFK(); gui:Destroy()
end).BackgroundColor3 = C.red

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
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y)
        end
    end)
end

-- Верх: скан + фильтр
local topPanel = mk("Frame", { Size = UDim2.new(1,-20,0,80), Position = UDim2.new(0,10,0,64),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(topPanel, 10); stroke(topPanel, C.border, 1, 0.4); pad(topPanel, 6)

local topRow1 = mk("Frame", { Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1, ZIndex = 3 }, topPanel)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,4), VerticalAlignment = Enum.VerticalAlignment.Center }, topRow1)

local function mkBtn(parent, text, col, cb, width, height)
    local b = mk("TextButton", { Size = UDim2.new(width or 1/2, -2, 1, 0), BackgroundColor3 = col, BackgroundTransparency = 0.85,
        BorderSizePixel = 0, Text = text, TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, parent)
    round(b, 6); stroke(b, col, 1, 0.3)
    if height then b.Size = UDim2.new(width or 1/2, -2, 0, height) end
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end

local scanStatusLbl
local rebuildList

local doScan = function()
    if scanStatusLbl then
        scanStatusLbl.Text = "скан..."
        scanStatusLbl.TextColor3 = C.cyan
    end
    task.spawn(function()
        local items, elapsed = scanStatic(function(i, total, source)
            if scanStatusLbl then
                scanStatusLbl.Text = ("%s %d/%d"):format(source, i, total)
            end
        end)
        S.Items = {}
        for _,it in ipairs(items) do S.Items[it.id] = it end
        S.ScanStats.items = #items
        S.ScanStats.time = elapsed
        if scanStatusLbl then
            scanStatusLbl.Text = ("%d товаров (%.2fs)"):format(#items, elapsed)
            scanStatusLbl.TextColor3 = #items > 0 and C.green or C.red
        end
        log(("скан: %d товаров за %.2fs"):format(#items, elapsed), #items > 0 and C.green or C.red)
        if rebuildList then rebuildList() end
    end)
end

mkBtn(topRow1, "Сканировать", C.accent, doScan, 0.30)
mkBtn(topRow1, "Выбрать всё", C.green, function()
    for id,_ in pairs(S.Items) do S.Selected[id] = true end
    saveCfg(); if rebuildList then rebuildList() end
end, 0.22)
mkBtn(topRow1, "Снять всё", C.red, function()
    S.Selected = {}; saveCfg(); if rebuildList then rebuildList() end
end, 0.22)
mkBtn(topRow1, "Сорт: цена", C.cyan, function()
    if S.SortBy == "price" then S.SortBy = "name"
    elseif S.SortBy == "name" then S.SortBy = "path"
    else S.SortBy = "price" end
    saveCfg(); if rebuildList then rebuildList() end
end, 0.22)

local searchBox = mk("TextBox", { Size = UDim2.new(1,-100,0,26), Position = UDim2.new(0,0,0,36),
    BackgroundColor3 = C.card, BorderSizePixel = 0, Text = "",
    PlaceholderText = "поиск по названию...", PlaceholderColor3 = C.dim,
    TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 4 }, topPanel)
round(searchBox, 6); stroke(searchBox, C.border, 1, 0.4); pad(searchBox, 6)
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    S.Search = searchBox.Text
    if rebuildList then rebuildList() end
end)

scanStatusLbl = mk("TextLabel", { Size = UDim2.new(0,94,0,26), Position = UDim2.new(1,-94,0,36),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, Text = "не сканировано",
    TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, ZIndex = 4 }, topPanel)
round(scanStatusLbl, 6); stroke(scanStatusLbl, C.dim, 1, 0.5)

-- Список
local listPanel = mk("Frame", { Size = UDim2.new(1,-20,0,520), Position = UDim2.new(0,10,0,150),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(listPanel, 10); stroke(listPanel, C.border, 1, 0.4); pad(listPanel, 5)

local listScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, ZIndex = 3 }, listPanel)
pcall(function() listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0,3) }, listScroll)

-- Низ: автобай
local bottomPanel = mk("Frame", { Size = UDim2.new(1,-20,0,90), Position = UDim2.new(0,10,0,678),
    BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 2 }, win)
round(bottomPanel, 10); stroke(bottomPanel, C.accent, 2, 0); pad(bottomPanel, 8)

local abStatusLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,18), Position = UDim2.new(0,0,0,0),
    BackgroundTransparency = 1, Text = "Автобай · OFF",
    TextColor3 = C.dim, Font = Enum.Font.GothamBlack, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, bottomPanel)

local abInfoLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,14), Position = UDim2.new(0,0,0,18),
    BackgroundTransparency = 1, Text = "выбрано: 0 · покупок: 0 · провал: 0",
    TextColor3 = C.text2, Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, bottomPanel)

local abBtnRow = mk("Frame", { Size = UDim2.new(1,0,0,36), Position = UDim2.new(0,0,0,38),
    BackgroundTransparency = 1, ZIndex = 4 }, bottomPanel)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,5), VerticalAlignment = Enum.VerticalAlignment.Center }, abBtnRow)

mkBtn(abBtnRow, "▶  АВТОБАЙ (fireprompt)", C.green, function()
    local count = 0
    for _ in pairs(S.Selected) do count = count + 1 end
    if count == 0 then log("ничего не выбрано", C.gold); return end
    if startAutoBuy() then
        abStatusLbl.Text = "Автобай · ON · "..count.." товаров"
        abStatusLbl.TextColor3 = C.green
    end
end, 0.65, 34)

mkBtn(abBtnRow, "⏹ СТОП", C.red, function()
    stopAutoBuy()
    abStatusLbl.Text = "Автобай · OFF"
    abStatusLbl.TextColor3 = C.dim
end, 0.33, 34)

-- Rebuild
rebuildList = function()
    for _,c in ipairs(listScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end

    local list = {}
    local searchLower = string.lower(S.Search or "")
    for id,item in pairs(S.Items) do
        if searchLower == "" or string.find(string.lower(item.name), searchLower, 1, true) then
            table.insert(list, item)
        end
    end

    if S.SortBy == "price" then
        table.sort(list, function(a, b)
            local pa = a.price or math.huge
            local pb = b.price or math.huge
            return pa < pb
        end)
    elseif S.SortBy == "name" then
        table.sort(list, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    else
        table.sort(list, function(a, b) return (a.path or "") < (b.path or "") end)
    end

    if #list == 0 then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,60), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = "Пусто. Нажми Сканировать\nСкан читает данные магазинов из workspace и ReplicatedStorage",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
            TextWrapped = true, ZIndex = 5 }, e)
        return
    end

    local withPrice = 0
    for _,i in ipairs(list) do if i.price then withPrice = withPrice + 1 end end

    local headerCard = mk("Frame", { Size = UDim2.new(1,0,0,24), BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 4 }, listScroll)
    round(headerCard, 5)
    mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
        BackgroundTransparency = 1, Text = ("Всего: %d · с ценой: %d · сорт: %s"):format(#list, withPrice, S.SortBy),
        TextColor3 = C.text2, Font = Enum.Font.GothamBold, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, headerCard)

    for i,item in ipairs(list) do
        if i > 500 then break end
        local id = item.id

        local row = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundColor3 = S.Selected[id] and Color3.fromRGB(30,60,40) or C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(row, 5)
        local rowStroke = stroke(row, S.Selected[id] and C.green or C.border, 1, 0.4)

        local cb = mk("Frame", { Size = UDim2.new(0,20,0,20), Position = UDim2.new(0,6,0.5,-10),
            BackgroundColor3 = S.Selected[id] and C.green or C.bg, BorderSizePixel = 0, ZIndex = 5 }, row)
        round(cb, 5); stroke(cb, S.Selected[id] and C.green or C.border2, 1, 0.4)
        if S.Selected[id] then
            mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "v",
                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, cb)
        end

        mk("TextLabel", { Size = UDim2.new(1,-260,0,16), Position = UDim2.new(0,34,0,2),
            BackgroundTransparency = 1, Text = item.name,
            TextColor3 = S.Selected[id] and C.green or C.text,
            Font = Enum.Font.GothamBold, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)
        local sub = item.source or "?"
        if item.path then sub = sub.." · "..item.path:sub(1, 60) end
        mk("TextLabel", { Size = UDim2.new(1,-260,0,10), Position = UDim2.new(0,34,0,18),
            BackgroundTransparency = 1, Text = sub,
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        local priceText = item.price and (tostring(item.price).." $") or "?"
        local priceColor = item.price and C.gold or C.dim
        mk("TextLabel", { Size = UDim2.new(0,88,0,24), Position = UDim2.new(1,-148,0.5,-12),
            BackgroundTransparency = 1, Text = priceText,
            TextColor3 = priceColor, Font = Enum.Font.GothamBlack, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, row)

        local buyBtn = mk("TextButton", { Size = UDim2.new(0,54,0,24), Position = UDim2.new(1,-56,0.5,-12),
            BackgroundColor3 = C.green, BackgroundTransparency = 0.8, BorderSizePixel = 0, Text = "Купить",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
            AutoButtonColor = false, Active = true, ZIndex = 6 }, row)
        round(buyBtn, 4); stroke(buyBtn, C.green, 1, 0.3)
        buyBtn.MouseButton1Click:Connect(function()
            pcall(function()
                local okB, why = buyOne(item)
                log(okB and ("✓ "..item.name.." — "..tostring(why)) or ("✗ "..item.name.." — "..tostring(why)), okB and C.green or C.red)
            end)
        end)

        local clickArea = mk("TextButton", { Size = UDim2.new(1,-112,1,0), Position = UDim2.new(0,0,0,0),
            BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 5 }, row)
        clickArea.MouseButton1Click:Connect(function()
            pcall(function()
                local now = not (S.Selected[id] == true)
                S.Selected[id] = now and true or nil
                saveCfg()
                cb.BackgroundColor3 = now and C.green or C.bg
                row.BackgroundColor3 = now and Color3.fromRGB(30,60,40) or C.card2
                rowStroke.Color = now and C.green or C.border
                local lbl = cb:FindFirstChildWhichIsA("TextLabel")
                if now and not lbl then
                    mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "v",
                        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 13,
                        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, cb)
                elseif not now and lbl then
                    lbl:Destroy()
                end
            end)
        end)
    end
end

-- Обновление статусов
task.spawn(function()
    while gui and gui.Parent do
        task.wait(0.3)
        pcall(function()
            local abOn = S.AutoThread ~= nil
            local selCount = 0
            for _ in pairs(S.Selected) do selCount = selCount + 1 end
            abStatusLbl.Text = abOn and ("Автобай · ON · "..selCount.." осталось") or "Автобай · OFF · выбрано: "..selCount
            abStatusLbl.TextColor3 = abOn and C.green or C.dim
            abInfoLbl.Text = ("покупок: %d · провал: %d · попыток: %d"):format(S.TotalBuySuccess, S.TotalBuyFail, S.TotalBuyAttempts)
        end)
    end
end)

print("[AutoBuy v8] UI готов")

task.spawn(function()
    task.wait(0.5)
    if S.AntiAFK then startAFK() end
    -- Автоскан при старте
    log("автоскан...", C.cyan)
    local items, elapsed = scanStatic()
    S.Items = {}
    for _,it in ipairs(items) do S.Items[it.id] = it end
    S.ScanStats.items = #items
    S.ScanStats.time = elapsed
    if scanStatusLbl then
        scanStatusLbl.Text = ("%d товаров (%.2fs)"):format(#items, elapsed)
        scanStatusLbl.TextColor3 = #items > 0 and C.green or C.red
    end
    log(("скан: %d товаров за %.2fs"):format(#items, elapsed), #items > 0 and C.green or C.red)
    rebuildList()
end)

log("Kaisar AutoBuy v8 готов", C.green)
log("Скан читает данные магазинов (workspace + ReplicatedStorage)", C.cyan)
log("Покупка через fireproximityprompt — без ТП", C.cyan)

end)

if ok then print("[Kaisar AutoBuy v8] OK")
else warn("[Kaisar AutoBuy v8] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
