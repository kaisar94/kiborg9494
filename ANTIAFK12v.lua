-- Luau, Roblox executor, client-side
-- Kaisar AutoBuy v9 — прямые Remote вызовы, универсальный парсер, разведка

print("[Kaisar AutoBuy v9] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local LP = Players.LocalPlayer

local API = {
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
}

-- ═════════ REMOTES ═════════
local function findRemote(path)
    local cur = RS
    for part in string.gmatch(path, "[^%.]+") do
        if not cur then return nil end
        cur = cur:FindFirstChild(part)
    end
    return cur
end

local REMOTES = {
    gearGetStock  = findRemote("GearShopShared.Net.GetStock"),
    gearBuy       = findRemote("GearShopShared.Net.BuyGear"),
    santaGetStock = findRemote("SantaShopRemotes.GetStock"),
    santaBuy      = findRemote("SantaShopRemotes.Buy"),
    eggBuy        = findRemote("EggMenuBuy"),
    seedBuy       = findRemote("BuySeed"),
    sellCrops     = findRemote("SellCrops"),
    -- Notify events (для реактивного обновления стока)
    seedNotify    = findRemote("SeedShopNotify"),
    seedRestock   = findRemote("SeedRestockNotify"),
    gearRestock   = findRemote("GearRestockNotify"),
    santaUpdated  = findRemote("SantaShopRemotes.StockUpdated"),
}

-- Проверка типов
local function rtype(r)
    if not r then return "NONE" end
    if r:IsA("RemoteFunction") then return "Function" end
    if r:IsA("RemoteEvent") then return "Event" end
    return r.ClassName
end
print(("[v9] gearGetStock=%s gearBuy=%s santaGetStock=%s santaBuy=%s eggBuy=%s seedBuy=%s"):format(
    rtype(REMOTES.gearGetStock), rtype(REMOTES.gearBuy),
    rtype(REMOTES.santaGetStock), rtype(REMOTES.santaBuy),
    rtype(REMOTES.eggBuy), rtype(REMOTES.seedBuy)
))

-- ═════════ ИНВОК С ТАЙМАУТОМ ═════════
local function safeInvoke(fn, timeout, ...)
    if not fn then return false, "no-remote" end
    if not fn:IsA("RemoteFunction") then return false, "not-function" end
    local done, result, ok2 = false, nil, false
    local args = {...}
    task.spawn(function()
        local ok3, r = pcall(function() return fn:InvokeServer(table.unpack(args)) end)
        done = true
        if ok3 then result = r; ok2 = true
        else result = r end
    end)
    local t0 = tick()
    while not done and tick() - t0 < (timeout or 3) do
        task.wait(0.05)
    end
    if not done then return false, "timeout" end
    return ok2, result
end

-- ═════════ ПАРСИНГ СТОКА ═════════
-- Универсальный: разбирает любую структуру, ищет {name, price, stock}
local PRICE_KEYS = {"Price","price","Cost","cost","Value","value","Amount","amount"}
local STOCK_KEYS = {"Stock","stock","Quantity","quantity","Count","count","Amount","amount","Left","left"}
local NAME_KEYS = {"Name","name","Item","item","ItemName","itemName","Id","id","Key","key","Type","type"}

local function pickFirst(obj, keys)
    for _,k in ipairs(keys) do
        local v = obj[k]
        if v ~= nil then
            local n = tonumber(v)
            if n then return n end
        end
    end
    return nil
end

local function pickString(obj, keys)
    for _,k in ipairs(keys) do
        local v = obj[k]
        if type(v) == "string" and v ~= "" then return v end
    end
    return nil
end

local function extractItem(obj, nameHint, source)
    if type(obj) ~= "table" then return nil end
    -- Проверка что это сам товар
    local price = pickFirst(obj, PRICE_KEYS)
    local name = pickString(obj, NAME_KEYS) or nameHint
    if not price or not name then return nil end
    local stock = pickFirst(obj, STOCK_KEYS)
    return {
        name = tostring(name),
        price = price,
        stock = stock,
        source = source,
    }
end

local function parseStock(data, source)
    local items = {}
    local seen = {}

    local function walk(obj, nameHint, depth)
        if depth > 6 then return end
        if type(obj) ~= "table" then return end
        -- Пробуем как товар
        local it = extractItem(obj, nameHint, source)
        if it then
            local key = it.name.."|"..it.price
            if not seen[key] then
                seen[key] = true
                table.insert(items, it)
            end
        end
        -- Рекурсия по вложенным
        for k, v in pairs(obj) do
            if type(v) == "table" then
                local hint = nil
                if type(k) == "string" and #k > 0 and #k < 50 and not tonumber(k) then
                    hint = k
                end
                walk(v, hint, depth + 1)
            end
        end
    end

    walk(data, nil, 0)
    return items
end

-- ═════════ ПОКУПКА ═════════
-- Пробуем 4 варианта сигнатуры, чтобы найти рабочий
local buySignature = nil  -- кэш рабочего формата

local function tryBuy(item, qty, remote)
    if not remote then return false, "no-remote" end
    qty = qty or 1

    local gold_before = getGold()

    local attempts = {}
    if buySignature then
        table.insert(attempts, buySignature)
    else
        -- Разные варианты
        table.insert(attempts, {name = "name,qty", args = {item.name, qty}})
        table.insert(attempts, {name = "name", args = {item.name}})
        table.insert(attempts, {name = "table{qty}", args = {{Name = item.name, Quantity = qty, Amount = qty}}})
        table.insert(attempts, {name = "table", args = {{Name = item.name}}})
    end

    for _, att in ipairs(attempts) do
        local ok2, result = safeInvoke(remote, 3, table.unpack(att.args))
        if ok2 then
            -- Проверка успеха: gold изменился ИЛИ вернулся true
            task.wait(0.1)
            local gold_after = getGold()
            if result == true or (gold_before and gold_after and gold_after < gold_before) then
                buySignature = att
                print(("[v9] рабочий Buy-формат: %s"):format(att.name))
                return true, "ok:"..att.name
            elseif result == nil then
                -- nil часто означает успех в Roblox
                if gold_before and gold_after and gold_after < gold_before then
                    buySignature = att
                    return true, "ok-gold:"..att.name
                end
            elseif type(result) == "string" and (string.find(result, "suc", 1, true) or string.find(result, "ok", 1, true)) then
                buySignature = att
                return true, "ok-str:"..att.name..":"..result
            end
        end
    end

    return false, "all-signatures-failed"
end

-- ═════════ ЗОЛОТО ═════════
local function getGold()
    local pg = LP:FindFirstChild("leaderstats")
    if not pg then return nil end
    for _,k in ipairs({"Gold","Coins","Money","Cash","SantaCoins","Gems","SantaCoin"}) do
        local v = pg:FindFirstChild(k)
        if v then
            local n = tonumber(v.Value)
            if n then return n end
        end
    end
    return nil
end

-- ═════════ STATE ═════════
local S = {
    Items = {},         -- [id] = {name, price, stock, source, remote}
    Selected = {},
    Search = "",
    ScanStatus = "не сканировано",
    AutoBuy = false,
    AutoThread = nil,
    BuyInterval = 0.3,
    Gold = nil,
    TotalBuyAttempts = 0,
    TotalBuySuccess = 0,
    TotalBuyFail = 0,
    LastAction = "—",
    DiagnosticLog = {},
}

local CFG = "kaisar_autobuy_v9.json"
local function loadCfg()
    if not API.readfile then return end
    local ok2, d = pcall(function() return readfile(CFG) end)
    if not ok2 or not d or d == "" then return end
    local ok3, c = pcall(function() return HttpSvc:JSONDecode(d) end)
    if ok3 and type(c) == "table" then
        if tonumber(c.BuyInterval) then S.BuyInterval = tonumber(c.BuyInterval) end
        if type(c.Selected) == "table" then
            for k, v in pairs(c.Selected) do if v then S.Selected[k] = true end end
        end
    end
end
local function saveCfg()
    if not API.writefile then return end
    local sel = {}
    for k, v in pairs(S.Selected) do if v then sel[k] = true end end
    pcall(function() writefile(CFG, HttpSvc:JSONEncode({BuyInterval = S.BuyInterval, Selected = sel})) end)
end
loadCfg()

-- PlayerGui
local PG
do
    local t0 = tick()
    while tick() - t0 < 15 do
        local ok2, p = pcall(function() return LP:FindFirstChildOfClass("PlayerGui") end)
        if ok2 and p then PG = p; break end
        task.wait(0.1)
    end
end
if not PG then warn("[v9] нет PlayerGui"); return end

for _, o in ipairs(PG:GetChildren()) do
    if o:IsA("ScreenGui") and string.find(o.Name, "KaisarAutoBuy", 1, true) then
        pcall(function() o:Destroy() end)
    end
end

-- ═════════ LOG ═════════
local logLines = {}
local function log(msg)
    table.insert(logLines, 1, tostring(msg))
    if #logLines > 60 then table.remove(logLines) end
    print("[v9] "..tostring(msg))
end

-- ═════════ UI COLORS / HELPERS ═════════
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
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = parent
    return o
end
local function round(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c end
local function stroke(o, col, th, tr)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1
    s.Transparency = tr or 0
    pcall(function() s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
    s.Parent = o; return s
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

-- ═════════ SCAN ═════════
local function scanAll()
    S.Items = {}
    S.DiagnosticLog = {}
    local total = 0

    log("=== СКАН ===")

    -- Gear Shop
    if REMOTES.gearGetStock then
        log("вызов GearShopShared.Net.GetStock...")
        local ok2, result = safeInvoke(REMOTES.gearGetStock, 5)
        if ok2 then
            log(("ответ GetStock (Gear): %s"):format(type(result)))
            -- Печатаем структуру для разведки
            if type(result) == "table" then
                local count = 0
                for k in pairs(result) do count = count + 1 end
                log(("  таблица, ключей: %d"):format(count))
                for k, v in pairs(result) do
                    log(("  [%s] %s"):format(tostring(k), type(v)))
                    if type(v) == "table" then
                        for k2, v2 in pairs(v) do
                            log(("    .%s = %s"):format(tostring(k2), tostring(v2)))
                        end
                    end
                    if count > 5 then break end
                end
                table.insert(S.DiagnosticLog, {source="gear", data=result})
            else
                log(("  значение: %s"):format(tostring(result)))
            end
            local items = parseStock(result, "gear")
            log(("  распарсено: %d товаров"):format(#items))
            for _, it in ipairs(items) do
                it.remote = REMOTES.gearBuy
                local id = "gear|"..it.name.."|"..it.price
                it.id = id
                S.Items[id] = it
                total = total + 1
            end
        else
            log(("GetStock (Gear) ошибка: %s"):format(tostring(result)))
        end
    end

    -- Santa Shop
    if REMOTES.santaGetStock then
        log("вызов SantaShopRemotes.GetStock...")
        local ok2, result = safeInvoke(REMOTES.santaGetStock, 5)
        if ok2 then
            log(("ответ GetStock (Santa): %s"):format(type(result)))
            if type(result) == "table" then
                local count = 0
                for k in pairs(result) do count = count + 1 end
                log(("  ключей: %d"):format(count))
                for k, v in pairs(result) do
                    log(("  [%s] %s"):format(tostring(k), type(v)))
                    if type(v) == "table" then
                        for k2, v2 in pairs(v) do
                            log(("    .%s = %s"):format(tostring(k2), tostring(v2)))
                        end
                    end
                    if count > 5 then break end
                end
                table.insert(S.DiagnosticLog, {source="santa", data=result})
            end
            local items = parseStock(result, "santa")
            log(("  распарсено: %d"):format(#items))
            for _, it in ipairs(items) do
                it.remote = REMOTES.santaBuy
                local id = "santa|"..it.name.."|"..it.price
                it.id = id
                S.Items[id] = it
                total = total + 1
            end
        else
            log(("GetStock (Santa) ошибка: %s"):format(tostring(result)))
        end
    end

    -- Egg / Seed — нет GetStock, пробуем InvokeServer без аргументов чтобы словить сигнатуру
    if REMOTES.eggBuy then
        log("разведка EggMenuBuy (без аргументов)...")
        local ok2, result = safeInvoke(REMOTES.eggBuy, 2)
        if ok2 then
            log(("EggMenuBuy() вернул: %s"):format(tostring(result)))
            if type(result) == "table" then
                local items = parseStock(result, "egg")
                if #items > 0 then
                    for _, it in ipairs(items) do
                        it.remote = REMOTES.eggBuy
                        local id = "egg|"..it.name.."|"..it.price
                        it.id = id
                        S.Items[id] = it
                        total = total + 1
                    end
                    log(("  из ответа: %d товаров"):format(#items))
                end
            end
        else
            log(("EggMenuBuy() ошибка (это нормально): %s"):format(tostring(result)))
        end
    end

    if REMOTES.seedBuy then
        log("разведка BuySeed (без аргументов)...")
        local ok2, result = safeInvoke(REMOTES.seedBuy, 2)
        if ok2 then
            log(("BuySeed() вернул: %s"):format(tostring(result)))
        else
            log(("BuySeed() ошибка: %s"):format(tostring(result)))
        end
    end

    S.Gold = getGold()
    log(("скан завершён: %d товаров, gold=%s"):format(total, tostring(S.Gold)))

    return total
end

-- ═════════ BUY ONE ═════════
local function buyOne(item, qty)
    if not item then return false, "no-item" end
    if not item.remote then return false, "no-remote" end
    qty = qty or 1
    local ok2, why = tryBuy(item, qty, item.remote)
    return ok2, why
end

-- ═════════ AUTOBUY LOOP ═════════
local function startAutoBuy()
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    local queue = {}
    for id, v in pairs(S.Selected) do
        if v and S.Items[id] then table.insert(queue, S.Items[id]) end
    end
    if #queue == 0 then log("нет выбранных"); return false end
    table.sort(queue, function(a, b) return (a.price or 0) < (b.price or 0) end)
    log(("=== АВТОБАЙ: %d товаров ==="):format(#queue))
    S.AutoBuy = true
    S.AutoThread = task.spawn(function()
        for i, item in ipairs(queue) do
            if not S.AutoBuy then break end
            S.TotalBuyAttempts = S.TotalBuyAttempts + 1
            S.LastAction = item.name
            local okB, why = buyOne(item, 1)
            if okB then
                S.TotalBuySuccess = S.TotalBuySuccess + 1
                log(("✓ [%d/%d] %s (%s) — %s"):format(i, #queue, item.name, tostring(item.price or "?"), tostring(why)))
                S.Selected[item.id] = nil
                saveCfg()
            else
                S.TotalBuyFail = S.TotalBuyFail + 1
                log(("✗ [%d/%d] %s — %s"):format(i, #queue, item.name, tostring(why)))
            end
            task.wait(S.BuyInterval)
        end
        log(("=== АВТОБАЙ: %d OK / %d FAIL ==="):format(S.TotalBuySuccess, S.TotalBuyFail))
        S.AutoBuy = false
        S.AutoThread = nil
        S.Gold = getGold()
    end)
    return true
end

local function stopAutoBuy()
    S.AutoBuy = false
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    log("автобай остановлен")
end

-- ═════════ UI ═════════
local gui = Instance.new("ScreenGui")
gui.Name = "KaisarAutoBuyV9"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
pcall(function() gui.ZIndexBehavior = Enum.ZIndexBehavior.Global end)
pcall(function() gui.IgnoreGuiInset = true end)
gui.Parent = PG

local WIN_W, WIN_H = 620, 780
local win = mk("Frame", { Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0.5, -WIN_W/2, 0.5, -WIN_H/2),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1 }, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 16)
local accentBar = mk("Frame", { Size = UDim2.new(1, -4, 0, 3), Position = UDim2.new(0, 2, 0, 0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.cyan, 0)

local logoF = mk("Frame", { Size = UDim2.new(0, 36, 0, 36), Position = UDim2.new(0, 12, 0, 10),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 10); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 20, ZIndex = 4 }, logoF)
mk("TextLabel", { Size = UDim2.new(0, 400, 0, 20), Position = UDim2.new(0, 58, 0, 8),
    BackgroundTransparency = 1, Text = "AUTO BUY · REMOTE", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)
local verBadge = mk("TextLabel", { Size = UDim2.new(0, 40, 0, 14), Position = UDim2.new(0, 190, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v9",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, header)
round(verBadge, 4)

local function mkHeaderBtn(text, x, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, x, 0.5, -13),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false, Active = true, ZIndex = 4 }, header)
    round(b, 7); stroke(b, C.border, 1)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end
mkHeaderBtn("X", -30, C.red, function()
    saveCfg(); stopAutoBuy(); gui:Destroy()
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
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end)
end

-- Верхняя панель
local topPanel = mk("Frame", { Size = UDim2.new(1, -20, 0, 86), Position = UDim2.new(0, 10, 0, 64),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(topPanel, 10); stroke(topPanel, C.border, 1, 0.4); pad(topPanel, 6)

local topRow1 = mk("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, ZIndex = 3 }, topPanel)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, topRow1)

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

mkBtn(topRow1, "Сканировать (Remote)", C.accent, function()
    task.spawn(function()
        if scanStatusLbl then
            scanStatusLbl.Text = "скан..."
            scanStatusLbl.TextColor3 = C.cyan
        end
        local n = scanAll()
        if scanStatusLbl then
            scanStatusLbl.Text = ("%d товаров · gold: %s"):format(n, tostring(S.Gold or "?"))
            scanStatusLbl.TextColor3 = n > 0 and C.green or C.red
        end
        if rebuildList then rebuildList() end
    end)
end, 0.34)

mkBtn(topRow1, "Выбрать всё", C.green, function()
    for id, _ in pairs(S.Items) do S.Selected[id] = true end
    saveCfg(); if rebuildList then rebuildList() end
end, 0.22)

mkBtn(topRow1, "Снять", C.red, function()
    S.Selected = {}; saveCfg(); if rebuildList then rebuildList() end
end, 0.22)

mkBtn(topRow1, "Разведка в консоль", C.cyan, function()
    print("════════ ДИАГНОСТИКА v9 ════════")
    for _, d in ipairs(S.DiagnosticLog) do
        print(("--- %s ---"):format(d.source))
        local function dump(tbl, indent)
            indent = indent or ""
            if type(tbl) ~= "table" then
                print(indent..tostring(tbl))
                return
            end
            for k, v in pairs(tbl) do
                if type(v) == "table" then
                    print(indent..tostring(k).." = {")
                    dump(v, indent.."  ")
                    print(indent.."}")
                else
                    print(indent..tostring(k).." = "..tostring(v))
                end
            end
        end
        dump(d.data)
    end
    print("═══════════════════════════════════════")
    log("диагностика выведена в консоль (F9)")
end, 0.22)

-- Поиск
local searchBox = mk("TextBox", { Size = UDim2.new(1, -170, 0, 26), Position = UDim2.new(0, 0, 0, 40),
    BackgroundColor3 = C.card, BorderSizePixel = 0, Text = "",
    PlaceholderText = "поиск...", PlaceholderColor3 = C.dim,
    TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 4 }, topPanel)
round(searchBox, 6); stroke(searchBox, C.border, 1, 0.4); pad(searchBox, 6)
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    S.Search = searchBox.Text
    if rebuildList then rebuildList() end
end)

scanStatusLbl = mk("TextLabel", { Size = UDim2.new(0, 160, 0, 26), Position = UDim2.new(1, -164, 0, 40),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, Text = "не сканировано",
    TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, topPanel)
round(scanStatusLbl, 6); stroke(scanStatusLbl, C.dim, 1, 0.5)

-- Список
local listPanel = mk("Frame", { Size = UDim2.new(1, -20, 0, 510), Position = UDim2.new(0, 10, 0, 156),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(listPanel, 10); stroke(listPanel, C.border, 1, 0.4); pad(listPanel, 5)

local listScroll = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0, 0, 0, 0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, ZIndex = 3 }, listPanel)
pcall(function() listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, listScroll)

-- Низ: автобай + лог
local bottomPanel = mk("Frame", { Size = UDim2.new(1, -20, 0, 90), Position = UDim2.new(0, 10, 0, 678),
    BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 2 }, win)
round(bottomPanel, 10); stroke(bottomPanel, C.accent, 2, 0); pad(bottomPanel, 8)

local abStatusLbl = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 0, 0),
    BackgroundTransparency = 1, Text = "Автобай · OFF",
    TextColor3 = C.dim, Font = Enum.Font.GothamBlack, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, bottomPanel)

local abInfoLbl = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 0, 18),
    BackgroundTransparency = 1, Text = "выбрано: 0 · покупок: 0 · провал: 0",
    TextColor3 = C.text2, Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, bottomPanel)

local abBtnRow = mk("Frame", { Size = UDim2.new(1, 0, 0, 36), Position = UDim2.new(0, 0, 0, 38),
    BackgroundTransparency = 1, ZIndex = 4 }, bottomPanel)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center }, abBtnRow)

mkBtn(abBtnRow, "▶ АВТОБАЙ (выбранное)", C.green, function()
    local count = 0
    for _ in pairs(S.Selected) do count = count + 1 end
    if count == 0 then log("ничего не выбрано"); return end
    if startAutoBuy() then
        abStatusLbl.Text = "Автобай · ON · "..count.." товаров"
        abStatusLbl.TextColor3 = C.green
    end
end, 0.5, 34)

mkBtn(abBtnRow, "⏹ СТОП", C.red, function()
    stopAutoBuy()
    abStatusLbl.Text = "Автобай · OFF"
    abStatusLbl.TextColor3 = C.dim
end, 0.24, 34)

mkBtn(abBtnRow, "🔄 Gold", C.gold, function()
    S.Gold = getGold()
    log(("gold = %s"):format(tostring(S.Gold)))
end, 0.24, 34)

-- Rebuild list
rebuildList = function()
    for _, c in ipairs(listScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end

    local list = {}
    local searchLower = string.lower(S.Search or "")
    for id, item in pairs(S.Items) do
        if searchLower == "" or string.find(string.lower(item.name), searchLower, 1, true) then
            table.insert(list, item)
        end
    end

    table.sort(list, function(a, b)
        local pa = a.price or math.huge
        local pb = b.price or math.huge
        return pa < pb
    end)

    if #list == 0 then
        local e = mk("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 10, 0, 0),
            BackgroundTransparency = 1, Text = "Пусто. Нажми Сканировать\nЕсли пусто — нажми Разведка и скинь консоль (F9)",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
            TextWrapped = true, ZIndex = 5 }, e)
        return
    end

    local headerCard = mk("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 4 }, listScroll)
    round(headerCard, 5)
    mk("TextLabel", { Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1, Text = ("Товаров: %d · gold: %s"):format(#list, tostring(S.Gold or "?")),
        TextColor3 = C.text2, Font = Enum.Font.GothamBold, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, headerCard)

    for i, item in ipairs(list) do
        if i > 500 then break end
        local id = item.id
        local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = S.Selected[id] and Color3.fromRGB(30, 60, 40) or C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(row, 5)
        local rowStroke = stroke(row, S.Selected[id] and C.green or C.border, 1, 0.4)

        local cb = mk("Frame", { Size = UDim2.new(0, 20, 0, 20), Position = UDim2.new(0, 6, 0.5, -10),
            BackgroundColor3 = S.Selected[id] and C.green or C.bg, BorderSizePixel = 0, ZIndex = 5 }, row)
        round(cb, 5); stroke(cb, S.Selected[id] and C.green or C.border2, 1, 0.4)
        if S.Selected[id] then
            mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "v",
                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, cb)
        end

        -- Источник-иконка
        local srcColor = item.source == "gear" and C.accent2 or (item.source == "santa" and C.neon or (item.source == "egg" and C.gold or C.green))
        local srcIcon = mk("Frame", { Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(0, 32, 0.5, -11),
            BackgroundColor3 = srcColor, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 5 }, row)
        round(srcIcon, 5)
        mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
            Text = string.sub(tostring(item.source or "?"), 1, 1):upper(),
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, srcIcon)

        mk("TextLabel", { Size = UDim2.new(1, -280, 0, 16), Position = UDim2.new(0, 62, 0, 2),
            BackgroundTransparency = 1, Text = item.name,
            TextColor3 = S.Selected[id] and C.green or C.text,
            Font = Enum.Font.GothamBold, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)
        local sub = ("%s · stock: %s"):format(tostring(item.source), tostring(item.stock or "?"))
        mk("TextLabel", { Size = UDim2.new(1, -280, 0, 10), Position = UDim2.new(0, 62, 0, 18),
            BackgroundTransparency = 1, Text = sub,
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        local priceText = item.price and (tostring(item.price).." $") or "?"
        mk("TextLabel", { Size = UDim2.new(0, 88, 0, 24), Position = UDim2.new(1, -154, 0.5, -12),
            BackgroundTransparency = 1, Text = priceText,
            TextColor3 = C.gold, Font = Enum.Font.GothamBlack, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, row)

        local buyBtn = mk("TextButton", { Size = UDim2.new(0, 54, 0, 24), Position = UDim2.new(1, -60, 0.5, -12),
            BackgroundColor3 = C.green, BackgroundTransparency = 0.8, BorderSizePixel = 0, Text = "Купить",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
            AutoButtonColor = false, Active = true, ZIndex = 6 }, row)
        round(buyBtn, 4); stroke(buyBtn, C.green, 1, 0.3)
        buyBtn.MouseButton1Click:Connect(function()
            pcall(function()
                local okB, why = buyOne(item, 1)
                log(okB and ("✓ "..item.name.." — "..tostring(why)) or ("✗ "..item.name.." — "..tostring(why)))
                S.Gold = getGold()
            end)
        end)

        local clickArea = mk("TextButton", { Size = UDim2.new(1, -120, 1, 0), Position = UDim2.new(0, 0, 0, 0),
            BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 5 }, row)
        clickArea.MouseButton1Click:Connect(function()
            pcall(function()
                local now = not (S.Selected[id] == true)
                S.Selected[id] = now and true or nil
                saveCfg()
                cb.BackgroundColor3 = now and C.green or C.bg
                row.BackgroundColor3 = now and Color3.fromRGB(30, 60, 40) or C.card2
                rowStroke.Color = now and C.green or C.border
                local lbl = cb:FindFirstChildWhichIsA("TextLabel")
                if now and not lbl then
                    mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "v",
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
        task.wait(0.4)
        pcall(function()
            local abOn = S.AutoBuy
            local selCount = 0
            for _ in pairs(S.Selected) do selCount = selCount + 1 end
            abStatusLbl.Text = abOn and ("Автобай · ON · "..selCount.." осталось · "..S.LastAction) or ("Автобай · OFF · выбрано: "..selCount)
            abStatusLbl.TextColor3 = abOn and C.green or C.dim
            abInfoLbl.Text = ("покупок: %d · провал: %d · gold: %s"):format(S.TotalBuySuccess, S.TotalBuyFail, tostring(S.Gold or "?"))
        end)
    end
end)

print("[v9] UI готов")

-- Автоскан при старте
task.spawn(function()
    task.wait(0.5)
    log("автоскан при старте...")
    local n = scanAll()
    if scanStatusLbl then
        scanStatusLbl.Text = ("%d товаров · gold: %s"):format(n, tostring(S.Gold or "?"))
        scanStatusLbl.TextColor3 = n > 0 and C.green or C.red
    end
    rebuildList()
end)

log("Kaisar AutoBuy v9 готов")
log("Использует прямые Remote вызовы — БЕЗ UI, БЕЗ ТП, БЕЗ prompt")
log("Если товаров 0 — нажми Разведка в консоль (F9) и скинь что вывелось")

end)

if ok then print("[Kaisar AutoBuy v9] OK")
else warn("[Kaisar AutoBuy v9] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
