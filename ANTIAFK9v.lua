-- Luau, Roblox executor, client-side
-- Kaisar AutoBuy v7 — БЕЗ ТП, полный список цен, автобай через fireprompt/clickdetector

print("[Kaisar AutoBuy v7] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local WS = workspace
local LP = Players.LocalPlayer

local VIM = nil; do local o,s = pcall(function() return game:GetService("VirtualInputManager") end); if o and s then VIM = s end end
local VU = nil; do local o,s = pcall(function() return game:GetService("VirtualUser") end); if o and s then VU = s end end
local vim_ok = false
if VIM then vim_ok = pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.A, false, game) end) end
local vu_ok = false
if VU then vu_ok = pcall(function() VU:CaptureController() end) end

local API = {
    fireclickdetector = type(fireclickdetector) == "function",
    fireproximityprompt = type(fireproximityprompt) == "function",
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
}

local function _clamp(v,mn,mx) if v<mn then return mn end if v>mx then return mx end return v end

-- Магазины
local SHOP_DEFS = {
    eggs  = {category="eggs",  name="Яйца",   icon="E", color=Color3.fromRGB(250,204,21), keywords={"eggshopnpc","eggshop"}},
    gear  = {category="gear",  name="Тулы",   icon="T", color=Color3.fromRGB(99,102,241),  keywords={"gearshopnpc","gearshop"}},
    seeds = {category="seeds", name="Семена", icon="S", color=Color3.fromRGB(34,197,94),   keywords={"seedshopnpc","seedshop"}},
    event = {category="event", name="Ивент",  icon="G", color=Color3.fromRGB(217,70,239),  keywords={"shopelfnpc","shopelf"}},
}

local function compact(str)
    if type(str) ~= "string" then return "" end
    local s = string.lower(str)
    s = string.gsub(s, "%s+", "")
    s = string.gsub(s, "_", "")
    s = string.gsub(s, "%-", "")
    return s
end

local function detectShopCategory(name)
    local c = compact(name)
    if c == "" then return nil end
    for cat, def in pairs(SHOP_DEFS) do
        for _,kw in ipairs(def.keywords) do
            if c == kw then return cat, "exact" end
        end
    end
    for cat, def in pairs(SHOP_DEFS) do
        for _,kw in ipairs(def.keywords) do
            if string.find(c, kw, 1, true) then return cat, "contains" end
        end
    end
    return nil
end

-- Извлечь цену из строки
local function parsePriceFromText(txt)
    if type(txt) ~= "string" or txt == "" then return nil end
    local low = string.lower(txt)
    -- Атрибуты с $
    local dollar = string.match(txt, "%$(%d[%d,]*)")
    if dollar then return tonumber(string.gsub(dollar, ",", "")) end
    -- Просто число в поле (полностью)
    local num = string.match(txt, "^%s*(%d[%d,]*)%s*$")
    if num then return tonumber(string.gsub(num, ",", "")) end
    -- "X $" или "X coins"
    local num2 = string.match(txt, "(%d[%d,]*)%s*%$")
    if num2 then return tonumber(string.gsub(num2, ",", "")) end
    -- Ключевые слова
    if string.find(low, "price", 1, true) or string.find(low, "cost", 1, true) or string.find(low, "цена", 1, true) then
        local n3 = string.match(txt, "(%d[%d,]*)")
        if n3 then return tonumber(string.gsub(n3, ",", "")) end
    end
    return nil
end

-- Агрессивный поиск цены у кнопки
local function findPriceAggressive(btn)
    -- 1. Атрибуты самого btn или parent
    local objects = {btn, btn.Parent}
    for _,o in ipairs(objects) do
        if o then
            for _,attr in ipairs({"Price","Cost","Value","Amount","price","cost","Gold","Coins","Gems"}) do
                local ok2,v = pcall(function() return o:GetAttribute(attr) end)
                if ok2 and v ~= nil and tonumber(v) then return tonumber(v) end
            end
        end
    end

    -- 2. Если TextButton — сам текст
    if btn:IsA("TextButton") then
        local p = parsePriceFromText(btn.Text)
        if p then return p end
    end

    -- 3. Siblings (все потомки parent)
    local parent = btn.Parent
    if parent then
        local ok2, desc = pcall(function() return parent:GetDescendants() end)
        if ok2 and desc then
            for _,s in ipairs(desc) do
                if s ~= btn and (s:IsA("TextLabel") or s:IsA("TextButton")) then
                    local p = parsePriceFromText(s.Text or "")
                    if p then return p end
                end
            end
        end
        -- 4. NumberValue/IntValue/StringValue в parent
        for _,c in ipairs(parent:GetChildren()) do
            if c:IsA("NumberValue") or c:IsA("IntValue") then
                local n = c.Name:lower()
                if string.find(n, "price") or string.find(n, "cost") or string.find(n, "gold") or string.find(n, "coin") then
                    return tonumber(c.Value)
                end
            elseif c:IsA("StringValue") then
                local n = c.Name:lower()
                if string.find(n, "price") or string.find(n, "cost") then
                    local p = tonumber(c.Value)
                    if p then return p end
                end
            end
        end
    end

    -- 5. Поиск в родителе родителя (для сложных структур)
    local gp = parent and parent.Parent
    if gp then
        for _,c in ipairs(gp:GetChildren()) do
            if c:IsA("NumberValue") or c:IsA("IntValue") then
                local n = c.Name:lower()
                if string.find(n, "price") or string.find(n, "cost") then
                    return tonumber(c.Value)
                end
            end
        end
    end

    return nil
end

-- Агрессивный поиск имени у кнопки
local function findNameAggressive(btn)
    local candidates = {}

    -- 1. TextButton.Text (если не цена)
    if btn:IsA("TextButton") and btn.Text ~= "" and #btn.Text < 50 then
        if not parsePriceFromText(btn.Text) then
            table.insert(candidates, btn.Text)
        end
    end

    -- 2. Siblings TextLabels (не цены)
    local parent = btn.Parent
    if parent then
        local ok2, desc = pcall(function() return parent:GetDescendants() end)
        if ok2 and desc then
            for _,s in ipairs(desc) do
                if s ~= btn and s:IsA("TextLabel") and s.Visible and s.Text ~= "" and #s.Text < 60 then
                    if not parsePriceFromText(s.Text) then
                        table.insert(candidates, s.Text)
                    end
                end
            end
        end
    end

    -- 3. ImageLabel.Name или btn.Name (если содержит нормальное имя)
    if btn:IsA("ImageButton") then
        local par = btn.Parent
        if par then
            for _,c in ipairs(par:GetChildren()) do
                if c:IsA("ImageLabel") and c.Name ~= "" then
                    table.insert(candidates, c.Name)
                end
                if c:IsA("TextLabel") and not parsePriceFromText(c.Text or "") then
                    table.insert(candidates, c.Text)
                end
            end
        end
    end

    -- 4. Parent.Name как fallback
    if parent and parent.Name ~= "" then
        table.insert(candidates, parent.Name)
    end

    -- 5. Имя самой кнопки
    if btn.Name ~= "" and #btn.Name > 2 then
        table.insert(candidates, btn.Name)
    end

    -- Выбрать первое подходящее
    for _,c in ipairs(candidates) do
        local t = tostring(c)
        local low = t:lower()
        -- Не навигация
        if not (low == "close" or low == "cancel" or low == "back" or low == "x" or low == "×"
            or low == "buy" or low == "next" or low == "ok" or low == "далее" or low == "купить" and #t < 8) then
            if not parsePriceFromText(t) then
                return t
            end
        end
    end
    return candidates[1] and tostring(candidates[1]) or "?"
end

-- Цвета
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
local function grad(o,c1,c2,rot) local g=Instance.new("UIGradient"); g.Color=ColorSequence.new(c1,c2); g.Rotation=rot or 90; g.Parent=o; return g end
local function gradTri(o,c1,c2,c3,rot)
    local g=Instance.new("UIGradient")
    g.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,c1),ColorSequenceKeypoint.new(0.5,c2),ColorSequenceKeypoint.new(1,c3)})
    g.Rotation=rot or 90; g.Parent=o; return g
end
local function tween(o,ti,props) local t=TweenSvc:Create(o,ti,props); t:Play(); return t end

local function getHum() local c=LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c=LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getBP() return LP:FindFirstChildOfClass("Backpack") end
local function countBP()
    local n=0; local bp=getBP()
    if bp then for _,c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then n=n+1 end end end
    return n
end
local function countHand()
    local n=0; local ch=LP.Character
    if ch then for _,c in ipairs(ch:GetChildren()) do if c:IsA("Tool") then n=n+1 end end end
    return n
end
local function objPos(o)
    local ok2,p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        if o:IsA("Model") then
            local pp = o.PrimaryPart or o:FindFirstChild("HumanoidRootPart") or o:FindFirstChildWhichIsA("BasePart")
            return pp and pp.Position
        end
        return nil
    end)
    return ok2 and p or nil
end
local function sound(id)
    pcall(function()
        local s=Instance.new("Sound"); s.SoundId="rbxassetid://"..id
        s.Volume=0.22; s.Parent=SoundSvc; s:Play()
        task.delay(3, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967, fail=4612375236 }

-- БЕЗ ТП! Все открытия через fireproximityprompt / fireclickdetector

-- State
local S = {
    Shops = {},
    Items = {},
    Selected = {},
    Search = "",
    SortBy = "price",  -- price, name, category
    AutoBuyInterval = 0.3,
    Verbose = true,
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
    ScanStats = {shops=0, items=0, time=0},
}

local CFG = "kaisar_autobuy_v7.json"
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

-- PlayerGui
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

-- Log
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

-- Поиск NPC
local function findShopNPCs()
    local found = {}
    local ok2, desc = pcall(function() return WS:GetDescendants() end)
    if not ok2 or not desc then return found end
    for _,o in ipairs(desc) do
        pcall(function()
            local cat, how = detectShopCategory(o.Name)
            if cat then
                if not found[cat] then
                    found[cat] = {objs = {}, def = SHOP_DEFS[cat]}
                end
                local isDesc = false
                for _,existing in ipairs(found[cat].objs) do
                    if o:IsDescendantOf(existing) then isDesc = true; break end
                end
                if not isDesc then
                    table.insert(found[cat].objs, o)
                end
            end
        end)
    end
    return found
end

local function findInteract(npc)
    local prompt, click = nil, nil
    if not npc then return nil, nil end
    local p = npc:FindFirstChildWhichIsA("ProximityPrompt", true)
    if p and p.Enabled then prompt = p end
    local c = npc:FindFirstChildWhichIsA("ClickDetector", true)
    if c and c.Enabled ~= false then click = c end
    if npc:IsA("BasePart") then
        local pp = npc:FindFirstChildOfClass("ProximityPrompt")
        if pp and pp.Enabled then prompt = pp end
        local cc = npc:FindFirstChildOfClass("ClickDetector")
        if cc and cc.Enabled ~= false then click = cc end
    end
    return prompt, click
end

-- ═════════ UI HELPERS ═════════
local function getVisibleGuis()
    local list = {}
    for _,o in ipairs(PG:GetChildren()) do
        if o:IsA("ScreenGui") and o.Enabled and not string.find(o.Name, "KaisarAutoBuy", 1, true) then
            table.insert(list, o)
        end
    end
    return list
end

local function collectButtons(guis)
    local list = {}
    for _,gui in ipairs(guis) do
        local ok2, desc = pcall(function() return gui:GetDescendants() end)
        if ok2 and desc then
            for _,o in ipairs(desc) do
                if (o:IsA("TextButton") or o:IsA("ImageButton")) and o.Visible and o.AbsoluteSize.X > 20 and o.AbsoluteSize.Y > 20 then
                    table.insert(list, {btn = o, gui = gui})
                end
            end
        end
    end
    return list
end

local function looksLikeShop(guis)
    local buttons = collectButtons(guis)
    if #buttons == 0 then return false end
    if #buttons >= 4 then return true end
    for _,b in ipairs(buttons) do
        if findPriceAggressive(b.btn) then return true end
    end
    return false
end

local function findDialogFirstButton(guis)
    local buttons = collectButtons(guis)
    if #buttons == 0 then return nil end
    table.sort(buttons, function(a, b)
        local ay = a.btn.AbsolutePosition.Y
        local by = b.btn.AbsolutePosition.Y
        if math.abs(ay - by) > 20 then return ay < by end
        return a.btn.AbsolutePosition.X < b.btn.AbsolutePosition.X
    end)
    return buttons[1]
end

local function clickButton(btn)
    if not btn or not btn.Parent then return false end
    local pos = btn.AbsolutePosition
    local size = btn.AbsoluteSize
    local cx = pos.X + size.X / 2
    local cy = pos.Y + size.Y / 2

    if VU and vu_ok then
        local ok2 = pcall(function()
            VU:CaptureController()
            VU:Button1Down(Vector2.new(cx, cy))
            task.wait(0.04)
            VU:Button1Up(Vector2.new(cx, cy))
        end)
        if ok2 then return true end
    end
    if VIM and vim_ok then
        return pcall(function()
            VIM:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
            task.wait(0.04)
            VIM:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
        end)
    end
    return false
end

local function closeAllGuis()
    for _,gui in ipairs(getVisibleGuis()) do
        pcall(function() gui.Enabled = false end)
    end
    pcall(function()
        if VIM and vim_ok then
            VIM:SendKeyEvent(true, Enum.KeyCode.Escape, false, game)
            task.wait(0.03)
            VIM:SendKeyEvent(false, Enum.KeyCode.Escape, false, game)
        end
    end)
    task.wait(0.15)
end

-- ═════════ ОТКРЫТИЕ БЕЗ ТП ═════════
-- fireproximityprompt / fireclickdetector работают на любом расстоянии
local function openShopRemote(shop)
    if not shop or not shop.npc or not shop.npc.Parent then return nil end

    -- fire prompt (на любом расстоянии!)
    if shop.prompt and shop.prompt.Parent and shop.prompt.Enabled and API.fireproximityprompt then
        pcall(function() fireproximityprompt(shop.prompt) end)
        local hd = shop.prompt.HoldDuration or 0
        if hd > 0.1 then
            pcall(function() shop.prompt:InputHoldBegin() end)
            task.wait(math.min(hd + 0.1, 2))
            pcall(function() shop.prompt:InputHoldEnd() end)
        end
    end
    -- fire click
    if shop.click and shop.click.Parent and API.fireclickdetector then
        pcall(function() fireclickdetector(shop.click, 10) end)
    end
    -- VIM E fallback (на расстоянии тоже работает, т.к. клиент отправляет)
    if VIM and vim_ok and shop.prompt then
        task.wait(0.05)
        pcall(function()
            VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
            task.wait(0.08)
            VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
        end)
    end

    task.wait(0.75)

    -- Клик по первой кнопке диалога если это диалог
    local iterations = 0
    while iterations < 3 do
        iterations = iterations + 1
        local guis = getVisibleGuis()
        if #guis == 0 then return nil end

        if looksLikeShop(guis) then
            log(("    → магазин открыт"):format(), C.green)
            return guis
        end

        local firstBtn = findDialogFirstButton(guis)
        if not firstBtn then
            log("    → диалог без кнопок", C.orange)
            return guis
        end

        local btnText = (firstBtn.btn.Text and #firstBtn.btn.Text > 0 and #firstBtn.btn.Text < 40) and firstBtn.btn.Text or firstBtn.btn.Name
        log(("    → диалог: клик [%s]"):format(btnText), C.cyan)
        clickButton(firstBtn.btn)
        task.wait(0.7)
    end

    return getVisibleGuis()
end

-- Парсинг кнопок товаров
local function findProductButtons(guis)
    local results = {}
    for _,gui in ipairs(guis) do
        local ok2, desc = pcall(function() return gui:GetDescendants() end)
        if ok2 and desc then
            for _,o in ipairs(desc) do
                if (o:IsA("TextButton") or o:IsA("ImageButton")) and o.Visible and o.AbsoluteSize.Magnitude > 0 then
                    -- Навигация?
                    local txt = ""
                    if o:IsA("TextButton") then txt = o.Text or "" end
                    local lowTxt = string.lower(txt)
                    local isControl = false
                    for _,bad in ipairs({"close","cancel","back","exit","x","×","esc","назад","закрыть","next","далее","buy","купить","ok"}) do
                        if lowTxt == bad then isControl = true; break end
                    end

                    if not isControl then
                        local price = findPriceAggressive(o)
                        local name = findNameAggressive(o)

                        if name and name ~= "" and name ~= "?" then
                            table.insert(results, {
                                btn = o,
                                name = name,
                                price = price,
                                gui = gui,
                                parentName = o.Parent and o.Parent.Name or "?",
                            })
                        end
                    end
                end
            end
        end
    end
    return results
end

-- Скан магазина — БЕЗ ТП
local function scanShop(shop, cat, def)
    local items = {}
    if not shop.npc then return items end
    log(("  сканирую %s..."):format(def.name), C.cyan)

    local guis = openShopRemote(shop)
    if not guis or #guis == 0 then
        log("    ⚠ магазин не открылся (fireprompt не сработал)", C.red)
        closeAllGuis()
        return items
    end

    local buttons = findProductButtons(guis)
    log(("    кнопок-товаров: %d"):format(#buttons), C.text2)

    local withPrice = 0
    for _,b in ipairs(buttons) do
        local itemName = b.name
        local priceStr = b.price and tostring(b.price) or ""
        local idKey = "btn|"..cat.."|"..itemName.."|"..priceStr
        if not S.Items[idKey] then
            items[idKey] = {
                id = idKey,
                name = itemName,
                price = b.price,
                priceStr = priceStr,
                category = cat,
                shopName = def.name,
                shopIcon = def.icon,
                shopColor = def.color,
                kind = "ui.button",
                shop = shop,
            }
            if b.price then withPrice = withPrice + 1 end
        end
    end

    log(("    добавлено %d (с ценой: %d)"):format(#buttons, withPrice), C.green)
    closeAllGuis()
    return items
end

-- Скан всех магазинов
local function scanAllShops(onProgress)
    local t0 = tick()
    S.Shops = {}
    S.Items = {}

    log("поиск NPC магазинов...", C.cyan)
    local npcs = findShopNPCs()

    local shopCount = 0
    local totalItems = 0

    for cat, info in pairs(npcs) do
        for _,npc in ipairs(info.objs) do
            if npc and npc.Parent then
                local prompt, click = findInteract(npc)
                local shop = {
                    npc = npc,
                    prompt = prompt,
                    click = click,
                    def = info.def,
                    category = cat,
                    items = {},
                }
                if not S.Shops[cat] then
                    S.Shops[cat] = {def=info.def, list={}, items={}}
                end
                table.insert(S.Shops[cat].list, shop)
                shopCount = shopCount + 1
                log(("найден %s: %s"):format(info.def.name, npc.Name), info.def.color)

                local items = scanShop(shop, cat, info.def)
                local count = 0
                for id,item in pairs(items) do
                    if not S.Items[id] then
                        S.Items[id] = item
                        table.insert(S.Shops[cat].items, id)
                        count = count + 1
                        totalItems = totalItems + 1
                    end
                end
            end
        end
    end

    S.ScanStats.shops = shopCount
    S.ScanStats.items = totalItems
    S.ScanStats.time = tick() - t0
    log(("=== ИТОГ: %d магазинов, %d товаров ==="):format(shopCount, totalItems), totalItems > 0 and C.green or C.red)
    return totalItems
end

-- Покупка БЕЗ ТП
local function buyOne(item)
    if not item or not item.shop or not item.shop.npc then return false, "no-shop" end
    if not item.shop.npc.Parent then return false, "npc-gone" end

    local beforeBP = countBP()
    local beforeHand = countHand()

    local guis = openShopRemote(item.shop)
    if not guis or #guis == 0 then return false, "shop-not-open" end

    local buttons = findProductButtons(guis)
    if #buttons == 0 then
        closeAllGuis()
        return false, "no-buttons"
    end

    -- Поиск кнопки по имени + цене
    local matched = nil
    for _,b in ipairs(buttons) do
        if string.lower(b.name) == string.lower(item.name) then
            if not item.price or (b.price and b.price == item.price) then
                matched = b; break
            end
            if not matched then matched = b end
        end
    end

    if not matched then
        closeAllGuis()
        return false, "not-found"
    end

    clickButton(matched.btn)
    task.wait(0.4)

    local afterBP = countBP()
    local afterHand = countHand()

    closeAllGuis()
    task.wait(0.15)

    if afterBP > beforeBP then return true, "backpack+"..(afterBP-beforeBP) end
    if afterHand > beforeHand then return true, "hand+"..(afterHand-beforeHand) end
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
    -- Сортировка: сначала дешёвые
    table.sort(queue, function(a, b)
        local pa = a.price or math.huge
        local pb = b.price or math.huge
        return pa < pb
    end)
    log(("=== АВТОБАЙ: %d товаров (без ТП) ==="):format(#queue), C.green)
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
        local h=getHum(); if not h then return false end
        local d=Vector3.new(math.random(-10,10)/10,0,math.random(-10,10)/10)
        if d.Magnitude<0.1 then d=Vector3.new(1,0,0) end
        local ok2 = pcall(function() h:Move(d.Unit*5, false) end)
        task.wait(0.1)
        pcall(function() h:Move(Vector3.zero, false) end)
        return ok2
    end,
    jump = function()
        local h=getHum(); if not h then return false end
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
gui.Name = "KaisarAutoBuyV7"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
pcall(function() gui.ZIndexBehavior = Enum.ZIndexBehavior.Global end)
pcall(function() gui.IgnoreGuiInset = true end)
gui.Parent = PG

local miniPanel = mk("Frame", {
    Size = UDim2.new(0, 260, 0, 64), Position = UDim2.new(1, -272, 0, 12),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ZIndex = 50,
}, gui)
round(miniPanel, 10); stroke(miniPanel, C.cyan, 2, 0)
local miniAccent = mk("Frame", { Size = UDim2.new(0,3,1,-16), Position = UDim2.new(0,6,0,8),
    BackgroundColor3 = C.cyan, BorderSizePixel = 0, ZIndex = 51 }, miniPanel)
round(miniAccent, 2)
local miniDot = mk("Frame", { Size = UDim2.new(0,10,0,10), Position = UDim2.new(0,16,0,10),
    BackgroundColor3 = C.green, BorderSizePixel = 0, ZIndex = 52 }, miniPanel)
round(miniDot, 5)
mk("TextLabel", { Size = UDim2.new(1,-70,0,14), Position = UDim2.new(0,32,0,8),
    BackgroundTransparency = 1, Text = "Kaisar AutoBuy v7",
    TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, miniPanel)
local miniStatus = mk("TextLabel", { Size = UDim2.new(1,-20,0,12), Position = UDim2.new(0,12,0,26),
    BackgroundTransparency = 1, Text = "BUY:OFF · AFK:OFF",
    TextColor3 = C.dim, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, miniPanel)
local miniInfo = mk("TextLabel", { Size = UDim2.new(1,-20,0,12), Position = UDim2.new(0,12,0,40),
    BackgroundTransparency = 1, Text = "-",
    TextColor3 = C.cyan, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, miniPanel)
local miniOpen = mk("TextButton", { Size = UDim2.new(0,20,0,20), Position = UDim2.new(1,-26,0,8),
    BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = "□",
    TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
    AutoButtonColor = false, Active = true, ZIndex = 52 }, miniPanel)
round(miniOpen, 4); stroke(miniOpen, C.border, 1, 0.4)

do
    local dragging, ds, sp = false, nil, nil
    miniPanel.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true; ds = i.Position; sp = miniPanel.Position
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            miniPanel.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y)
        end
    end)
end

local WIN_W, WIN_H = 580, 780
local win = mk("Frame", { Size = UDim2.new(0,WIN_W,0,WIN_H),
    Position = UDim2.new(0.5,-WIN_W/2,0.5,-WIN_H/2),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1 }, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)

local header = mk("Frame", { Size = UDim2.new(1,0,0,56), BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 16)
mk("Frame", { Size = UDim2.new(1,0,0,26), Position = UDim2.new(0,0,1,-26),
    BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 2 }, header)
local accentBar = mk("Frame", { Size = UDim2.new(1,-4,0,3), Position = UDim2.new(0,2,0,0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.cyan, 0)

local logoF = mk("Frame", { Size = UDim2.new(0,36,0,36), Position = UDim2.new(0,12,0,10),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 10); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 20, ZIndex = 4 }, logoF)
mk("TextLabel", { Size = UDim2.new(0,400,0,20), Position = UDim2.new(0,58,0,8),
    BackgroundTransparency = 1, Text = "AUTO BUY · NO TP · FULL LIST", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)
local verBadge = mk("TextLabel", { Size = UDim2.new(0,40,0,14), Position = UDim2.new(0,190,0,12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v7",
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
mkHeaderBtn("−", -60, C.cyan, function()
    if win.Visible then win.Visible = false; miniPanel.Visible = true
    else win.Visible = true; miniPanel.Visible = false end
end)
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

-- Верхняя панель: скан + поиск + фильтр
local topPanel = mk("Frame", { Size = UDim2.new(1,-20,0,80), Position = UDim2.new(0,10,0,64),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(topPanel, 10); stroke(topPanel, C.border, 1, 0.4); pad(topPanel, 6)

-- Строка 1: кнопки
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

local scanStatusText = "не сканировано"
local scanBtnLabel
local scanStatusLbl

local rebuildList

local doScan = function()
    if scanStatusLbl then
        scanStatusLbl.Text = "скан..."
        scanStatusLbl.TextColor3 = C.cyan
    end
    task.spawn(function()
        local n = scanAllShops()
        local sc = 0
        for _ in pairs(S.Shops) do sc = sc + 1 end
        if scanStatusLbl then
            scanStatusLbl.Text = ("%d магазинов · %d товаров"):format(sc, n)
            scanStatusLbl.TextColor3 = n > 0 and C.green or C.red
        end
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
    elseif S.SortBy == "name" then S.SortBy = "category"
    else S.SortBy = "price" end
    saveCfg(); if rebuildList then rebuildList() end
end, 0.22)

-- Строка 2: поиск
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

-- Список товаров
local listPanel = mk("Frame", { Size = UDim2.new(1,-20,0,500), Position = UDim2.new(0,10,0,150),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(listPanel, 10); stroke(listPanel, C.border, 1, 0.4); pad(listPanel, 5)

local listScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, ZIndex = 3 }, listPanel)
pcall(function() listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0,3) }, listScroll)

-- Нижняя панель: автобай
local bottomPanel = mk("Frame", { Size = UDim2.new(1,-20,0,90), Position = UDim2.new(0,10,0,660),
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

mkBtn(abBtnRow, "▶  АВТОБАЙ (без ТП)", C.green, function()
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

-- ═════════ Rebuild списка ═════════
rebuildList = function()
    for _,c in ipairs(listScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end

    -- Собираем список всех items с учётом фильтра
    local list = {}
    local searchLower = string.lower(S.Search or "")
    for id,item in pairs(S.Items) do
        if searchLower == "" or string.find(string.lower(item.name), searchLower, 1, true) then
            table.insert(list, item)
        end
    end

    -- Сортировка
    if S.SortBy == "price" then
        table.sort(list, function(a, b)
            local pa = a.price or math.huge
            local pb = b.price or math.huge
            return pa < pb
        end)
    elseif S.SortBy == "name" then
        table.sort(list, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    else
        table.sort(list, function(a, b)
            if a.category ~= b.category then return a.category < b.category end
            return (a.price or math.huge) < (b.price or math.huge)
        end)
    end

    if #list == 0 then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = "Пусто. Нажми Сканировать\nСкан не требует ТП — открывает магазины удалённо",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
            TextWrapped = true, ZIndex = 5 }, e)
        return
    end

    -- Заголовок с количеством
    local headerCard = mk("Frame", { Size = UDim2.new(1,0,0,24), BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 4 }, listScroll)
    round(headerCard, 5)
    mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
        BackgroundTransparency = 1, Text = ("Всего: %d · с ценой: %d · сорт: %s"):format(
            #list,
            (function() local n=0 for _,i in ipairs(list) do if i.price then n=n+1 end end return n end)(),
            S.SortBy
        ),
        TextColor3 = C.text2, Font = Enum.Font.GothamBold, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, headerCard)

    for i,item in ipairs(list) do
        if i > 500 then break end  -- защита от лагов
        local id = item.id
        local def = SHOP_DEFS[item.category] or {color=C.cyan, icon="?"}

        local row = mk("Frame", { Size = UDim2.new(1,0,0,32), BackgroundColor3 = S.Selected[id] and Color3.fromRGB(30,60,40) or C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(row, 5)
        local rowStroke = stroke(row, S.Selected[id] and C.green or C.border, 1, 0.4)

        -- Checkbox
        local cb = mk("Frame", { Size = UDim2.new(0,20,0,20), Position = UDim2.new(0,6,0.5,-10),
            BackgroundColor3 = S.Selected[id] and C.green or C.bg, BorderSizePixel = 0, ZIndex = 5 }, row)
        round(cb, 5); stroke(cb, S.Selected[id] and C.green or C.border2, 1, 0.4)
        if S.Selected[id] then
            mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "v",
                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, cb)
        end

        -- Иконка категории
        local iconBg = mk("Frame", { Size = UDim2.new(0,24,0,24), Position = UDim2.new(0,32,0.5,-12),
            BackgroundColor3 = def.color, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 5 }, row)
        round(iconBg, 5)
        mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = def.icon or "?",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, iconBg)

        -- Название
        mk("TextLabel", { Size = UDim2.new(1,-260,0,16), Position = UDim2.new(0,64,0,2),
            BackgroundTransparency = 1, Text = item.name,
            TextColor3 = S.Selected[id] and C.green or C.text,
            Font = Enum.Font.GothamBold, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)
        -- Подзаголовок
        mk("TextLabel", { Size = UDim2.new(1,-260,0,10), Position = UDim2.new(0,64,0,18),
            BackgroundTransparency = 1, Text = item.shopName or "?",
            TextColor3 = def.color, Font = Enum.Font.GothamMedium, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        -- Цена
        local priceText = item.price and (tostring(item.price).." $") or "?"
        local priceColor = item.price and C.gold or C.dim
        mk("TextLabel", { Size = UDim2.new(0,88,0,20), Position = UDim2.new(1,-148,0.5,-10),
            BackgroundTransparency = 1, Text = priceText,
            TextColor3 = priceColor, Font = Enum.Font.GothamBlack, TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, row)

        -- Кнопка "Купить" (одиночно)
        local buyBtn = mk("TextButton", { Size = UDim2.new(0,54,0,22), Position = UDim2.new(1,-56,0.5,-11),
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

        -- Клик по строке = выбрать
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

            miniStatus.Text = ("BUY:%s · AFK:%s"):format(abOn and "ON" or "OFF", S.AntiAFK and "ON" or "OFF")
            miniStatus.TextColor3 = (abOn or S.AntiAFK) and C.green or C.dim
            miniDot.BackgroundColor3 = (abOn or S.AntiAFK) and C.green or C.red
            miniInfo.Text = abOn and ("%d/%d · %s"):format(S.TotalBuySuccess, S.TotalBuyAttempts, S.LastBuyName) or "-"

            abStatusLbl.Text = abOn and ("Автобай · ON · "..selCount.." осталось") or "Автобай · OFF · выбрано: "..selCount
            abStatusLbl.TextColor3 = abOn and C.green or C.dim
            abInfoLbl.Text = ("покупок: %d · провал: %d · попыток: %d"):format(S.TotalBuySuccess, S.TotalBuyFail, S.TotalBuyAttempts)
        end)
    end
end)

miniOpen.MouseButton1Click:Connect(function()
    win.Visible = true; miniPanel.Visible = false
end)
miniPanel.Visible = false

-- Старт
print("[AutoBuy v7] UI готов")

task.spawn(function()
    task.wait(0.5)
    if S.AntiAFK then startAFK() end
end)

log("Kaisar AutoBuy v7 готов", C.green)
log("Нажми Сканировать — скрипт откроет все магазины удалённо (без ТП)", C.cyan)
log("Затем выбери товары и жми АВТОБАЙ внизу", C.cyan)

end)

if ok then print("[Kaisar AutoBuy v7] OK")
else warn("[Kaisar AutoBuy v7] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
