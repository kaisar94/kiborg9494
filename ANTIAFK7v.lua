-- Luau, Roblox executor, client-side
-- Kaisar AutoBuy v5 — открытие магазинов, скан UI, мгновенная покупка через кнопки

print("[Kaisar AutoBuy v5] BOOT")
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
    firetouchinterest = type(firetouchinterest) == "function",
    fireproximityprompt = type(fireproximityprompt) == "function",
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
}

local function _clamp(v, mn, mx) if v<mn then return mn end if v>mx then return mx end return v end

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

local function tpTo(p)
    if not p or not getRoot() then return false end
    local r = getRoot()
    pcall(function() r.CFrame = CFrame.new(p + Vector3.new(0, 3, 0)) end)
    task.wait(0.08)
    local r2 = getRoot()
    if r2 and (r2.Position-p).Magnitude < 15 then
        pcall(function() r2.AssemblyLinearVelocity=Vector3.zero; r2.AssemblyAngularVelocity=Vector3.zero end)
        return true
    end
    local h = getHum()
    if h then pcall(function() h:MoveTo(p) end) end
    task.wait(0.15)
    return true
end

-- State
local S = {
    Shops = {},        -- [category] = {npc=, prompt=, click=, def=, items={}}
    Items = {},        -- [itemId] = item
    Selected = {},
    Expanded = {},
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

local CFG = "kaisar_autobuy_v5.json"
local function loadCfg()
    if not API.readfile then return end
    local ok2,d = pcall(function() return readfile(CFG) end)
    if not ok2 or not d or d=="" then return end
    local ok3,c = pcall(function() return HttpSvc:JSONDecode(d) end)
    if ok3 and type(c)=="table" then
        if tonumber(c.AutoBuyInterval) then S.AutoBuyInterval = tonumber(c.AutoBuyInterval) end
        if c.AntiAFK ~= nil then S.AntiAFK = c.AntiAFK ~= false end
        if tonumber(c.AntiAFKMicro) then S.AntiAFKMicro = tonumber(c.AntiAFKMicro) end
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
            for i=1,math.min(12,#logLines) do
                local l = logLines[i]
                table.insert(arr, ('<font color="#%s">%s</font>'):format(l.color:ToHex(), l.text))
            end
            logLbl.Text = table.concat(arr, "\n")
        end)
    end
    print("[AutoBuy] "..tostring(msg))
end

-- ═════════ Поиск NPC магазинов ═════════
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
                -- Не добавлять дубликаты если это потомок уже добавленного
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

-- Найти prompt/click в NPC или его потомках
local function findInteract(npc)
    local prompt, click = nil, nil
    if not npc then return nil, nil end
    -- Прямой
    local p = npc:FindFirstChildWhichIsA("ProximityPrompt", true)
    if p and p.Enabled then prompt = p end
    local c = npc:FindFirstChildWhichIsA("ClickDetector", true)
    if c and c.Enabled ~= false then click = c end
    -- Или сам NPC это BasePart с prompt
    if npc:IsA("BasePart") then
        local pp = npc:FindFirstChildOfClass("ProximityPrompt")
        if pp and pp.Enabled then prompt = pp end
        local cc = npc:FindFirstChildOfClass("ClickDetector")
        if cc and cc.Enabled ~= false then click = cc end
    end
    return prompt, click
end

-- Открыть магазин: TP → fire prompt/click → wait
local function openShop(shop)
    if not shop or not shop.npc or not shop.npc.Parent then return false end
    local pos = objPos(shop.npc)
    if not pos then return false end

    -- TP к NPC
    tpTo(pos)
    task.wait(0.1)

    -- Активировать prompt
    if shop.prompt and shop.prompt.Parent and shop.prompt.Enabled then
        if API.fireproximityprompt then
            pcall(function() fireproximityprompt(shop.prompt) end)
        end
        -- Если есть HoldDuration — тоже
        local hd = shop.prompt.HoldDuration or 0
        if hd > 0.1 then
            pcall(function() shop.prompt:InputHoldBegin() end)
            task.wait(math.min(hd + 0.1, 2))
            pcall(function() shop.prompt:InputHoldEnd() end)
        end
    end
    -- Активировать click
    if shop.click and shop.click.Parent and API.fireclickdetector then
        pcall(function() fireclickdetector(shop.click, 10) end)
    end
    -- Fallback: VIM E
    if VIM and vim_ok and (shop.prompt or shop.click) then
        task.wait(0.05)
        pcall(function()
            VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
            task.wait(0.08)
            VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
        end)
    end

    task.wait(0.8)
    return true
end

-- Найти новые ScreenGui в PlayerGui (открывшиеся после openShop)
local function snapshotGuis()
    local set = {}
    for _,o in ipairs(PG:GetChildren()) do
        if o:IsA("ScreenGui") and not string.find(o.Name, "KaisarAutoBuy", 1, true) then
            set[o] = true
        end
    end
    return set
end

local function getNewGuis(beforeSet)
    local new = {}
    for _,o in ipairs(PG:GetChildren()) do
        if o:IsA("ScreenGui") and not string.find(o.Name, "KaisarAutoBuy", 1, true) then
            if not beforeSet[o] and o.Enabled then
                table.insert(new, o)
            end
        end
    end
    return new
end

-- Закрыть магазин: удалить/скрыть новые ScreenGui
local function closeGuis(newGuis)
    for _,gui in ipairs(newGuis) do
        pcall(function()
            gui.Enabled = false
            -- Не уничтожаем — вернёт игру при след. клике
        end)
    end
    -- Fallback: Escape
    pcall(function()
        if VIM and vim_ok then
            VIM:SendKeyEvent(true, Enum.KeyCode.Escape, false, game)
            task.wait(0.05)
            VIM:SendKeyEvent(false, Enum.KeyCode.Escape, false, game)
        end
    end)
    task.wait(0.2)
end

-- Поиск кнопок-товаров в UI
local function findProductButtons(guis)
    local results = {}
    for _,gui in ipairs(guis) do
        local ok2, desc = pcall(function() return gui:GetDescendants() end)
        if ok2 and desc then
            for _,o in ipairs(desc) do
                if o:IsA("TextButton") or o:IsA("ImageButton") then
                    if o.Visible and o.AbsoluteSize.Magnitude > 0 then
                        -- Собираем инфу о кнопке
                        local txt = ""
                        if o:IsA("TextButton") then txt = o.Text or "" end
                        local lowTxt = string.lower(txt)

                        -- Исключаем типичные кнопки управления
                        local isControl = false
                        for _,bad in ipairs({"close","cancel","back","exit","x","×","esc","назад","закрыть"}) do
                            if lowTxt == bad or lowTxt == bad.." " then isControl = true; break end
                        end

                        if not isControl then
                            -- Ищем цену и имя в кнопке и её окружении
                            local price = nil
                            local name = nil

                            -- 1. Текст самой кнопки может быть ценой
                            if string.find(lowTxt, "$", 1, true) or string.find(lowTxt, "цена", 1, true)
                                or string.find(lowTxt, "cost", 1, true) or string.find(lowTxt, "price", 1, true)
                                or string.match(txt, "^%d+$") or string.match(txt, "^%d+,%d+$") then
                                price = txt
                            elseif txt ~= "" and #txt < 40 then
                                -- Текст = имя товара
                                name = txt
                            end

                            -- 2. Смотрим siblings/parent на предмет цены и имени
                            local parent = o.Parent
                            if parent then
                                local foundLabels = {}
                                for _,s in ipairs(parent:GetChildren()) do
                                    if s:IsA("TextLabel") and s.Visible and s.Text and #s.Text > 0 and #s.Text < 60 then
                                        table.insert(foundLabels, s.Text)
                                    end
                                end
                                for _,t in ipairs(foundLabels) do
                                    local lowT = string.lower(t)
                                    if not price and (string.find(lowT, "$", 1, true) or string.match(t, "^%d+$") or string.find(lowT, "cost", 1, true)) then
                                        price = t
                                    elseif not name then
                                        name = t
                                    end
                                end
                            end

                            -- 3. Fallback: имя = имя parent ImageLabel или Frame
                            if not name and parent then
                                name = parent.Name
                            end

                            if name and name ~= "" then
                                table.insert(results, {
                                    btn = o,
                                    name = name,
                                    price = price,
                                    gui = gui,
                                    parentName = parent and parent.Name or "?",
                                })
                            end
                        end
                    end
                end
            end
        end
    end
    return results
end

-- Скан магазина: открыть → сканировать → закрыть
local function scanShopUI(shop, cat, def)
    local items = {}
    if not shop.npc then return items end
    log(("  прощупываю %s..."):format(def.name), C.cyan)

    local beforeGuis = snapshotGuis()
    local opened = openShop(shop)
    if not opened then
        log("    ⚠ не открылось", C.red)
        return items
    end

    local newGuis = getNewGuis(beforeGuis)
    if #newGuis == 0 then
        -- Может, UI уже был открыт раньше — используем все видимые Guis
        log("    нет новых Gui, пробую все видимые", C.dim)
        for _,o in ipairs(PG:GetChildren()) do
            if o:IsA("ScreenGui") and o.Enabled and not string.find(o.Name, "KaisarAutoBuy", 1, true) then
                table.insert(newGuis, o)
            end
        end
    end

    if #newGuis == 0 then
        log("    ⚠ ни одного ScreenGui не открылось", C.red)
        return items
    end

    log(("    открылось %d Gui"):format(#newGuis), C.text2)
    local buttons = findProductButtons(newGuis)
    log(("    кнопок найдено: %d"):format(#buttons), C.text2)

    for _,b in ipairs(buttons) do
        local itemName = b.name
        -- Уникальный ID — имя + цена + магазин
        local idKey = "btn|"..cat.."|"..itemName.."|"..tostring(b.price or "0")
        if not S.Items[idKey] then
            local item = {
                id = idKey,
                name = itemName,
                price = b.price,
                category = cat,
                shopName = def.name,
                shopIcon = def.icon,
                shopColor = def.color,
                kind = "ui.button",
                btnName = b.btn and b.btn.Name or "?",
                parentName = b.parentName,
                shop = shop,
            }
            items[item.id] = item
        end
    end

    -- Закрыть
    closeGuis(newGuis)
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

                log(("найден %s: %s (prompt=%s click=%s)"):format(
                    info.def.name, npc.Name,
                    prompt and "Y" or "N",
                    click and "Y" or "N"
                ), info.def.color)

                -- Прощупать UI
                local items = scanShopUI(shop, cat, info.def)
                local count = 0
                for id,item in pairs(items) do
                    if not S.Items[id] then
                        S.Items[id] = item
                        table.insert(S.Shops[cat].items, id)
                        count = count + 1
                        totalItems = totalItems + 1
                    end
                end
                log(("    добавлено %d товаров"):format(count), count > 0 and C.green or C.red)
                task.wait(0.2)
            end
        end
    end

    S.ScanStats.shops = shopCount
    S.ScanStats.items = totalItems
    S.ScanStats.time = tick() - t0
    log(("=== ИТОГ: %d магазинов, %d товаров ==="):format(shopCount, totalItems), totalItems > 0 and C.green or C.red)
    return totalItems
end

-- ═════════ ПОКУПКА ═════════
local function clickButton(btn)
    if not btn or not btn.Parent then return false end
    local pos = btn.AbsolutePosition
    local size = btn.AbsoluteSize
    local cx = pos.X + size.X / 2
    local cy = pos.Y + size.Y / 2

    -- VU клик
    if VU and vu_ok then
        local ok2 = pcall(function()
            VU:CaptureController()
            VU:Button1Down(Vector2.new(cx, cy))
            task.wait(0.05)
            VU:Button1Up(Vector2.new(cx, cy))
        end)
        if ok2 then return true end
    end

    -- VIM fallback
    if VIM and vim_ok then
        local ok3 = pcall(function()
            VIM:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
            task.wait(0.05)
            VIM:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
        end)
        return ok3
    end

    return false
end

-- Купить товар: открыть магазин → найти кнопку по имени → клик
local function buyOne(item)
    if not item or not item.shop or not item.shop.npc then return false, "no-shop" end
    local shop = item.shop
    if not shop.npc.Parent then return false, "npc-gone" end

    local beforeBP = countBP()
    local beforeHand = countHand()

    -- Открыть магазин
    local beforeGuis = snapshotGuis()
    local opened = openShop(shop)
    if not opened then return false, "shop-not-open" end

    local newGuis = getNewGuis(beforeGuis)
    if #newGuis == 0 then
        -- возможно уже открыт
        for _,o in ipairs(PG:GetChildren()) do
            if o:IsA("ScreenGui") and o.Enabled and not string.find(o.Name, "KaisarAutoBuy", 1, true) then
                table.insert(newGuis, o)
            end
        end
    end

    if #newGuis == 0 then return false, "no-ui" end

    local buttons = findProductButtons(newGuis)
    if #buttons == 0 then
        closeGuis(newGuis)
        return false, "no-buttons"
    end

    -- Найти нужную кнопку по имени и цене
    local matched = nil
    for _,b in ipairs(buttons) do
        local nameMatch = (string.lower(b.name) == string.lower(item.name))
        local priceMatch = (not item.price) or (b.price and string.lower(tostring(b.price)) == string.lower(tostring(item.price)))
        if nameMatch and priceMatch then
            matched = b
            break
        end
    end
    -- Если точного нет — только по имени
    if not matched then
        for _,b in ipairs(buttons) do
            if string.lower(b.name) == string.lower(item.name) then
                matched = b
                break
            end
        end
    end

    if not matched then
        closeGuis(newGuis)
        return false, "button-not-found"
    end

    -- Клик
    clickButton(matched.btn)
    task.wait(0.4)

    -- Проверка
    local afterBP = countBP()
    local afterHand = countHand()

    closeGuis(newGuis)
    task.wait(0.2)

    if afterBP > beforeBP then return true, "backpack+"..(afterBP-beforeBP) end
    if afterHand > beforeHand then return true, "hand+"..(afterHand-beforeHand) end
    return false, "no-change"
end

-- Автобай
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
    log(("=== АВТОБАЙ СТАРТ: %d товаров ==="):format(#queue), C.green)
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
                log(("✓ [%d/%d] %s — %s"):format(i, total, item.name, tostring(why)), C.green)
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
gui.Name = "KaisarAutoBuyV5"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
pcall(function() gui.ZIndexBehavior = Enum.ZIndexBehavior.Global end)
pcall(function() gui.IgnoreGuiInset = true end)
gui.Parent = PG

local function infoBadge(parent, text, color, order, height)
    local l = mk("TextLabel", { Size = UDim2.new(1,0,0,height or 24), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, Text = text, TextColor3 = color or C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(l, 7); stroke(l, color or C.cyan, 1, 0.5); pad(l, 4)
    return l
end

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
local miniTitle = mk("TextLabel", { Size = UDim2.new(1,-70,0,14), Position = UDim2.new(0,32,0,8),
    BackgroundTransparency = 1, Text = "Kaisar AutoBuy v5",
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

local WIN_W, WIN_H = 540, 740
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
mk("TextLabel", { Size = UDim2.new(0,340,0,20), Position = UDim2.new(0,58,0,8),
    BackgroundTransparency = 1, Text = "AUTO BUY · SCAN UI", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)
local verBadge = mk("TextLabel", { Size = UDim2.new(0,40,0,14), Position = UDim2.new(0,178,0,12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v5",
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

local tabBar = mk("Frame", { Size = UDim2.new(1,-20,0,38), Position = UDim2.new(0,10,0,64),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(tabBar, 10); stroke(tabBar, C.border, 1, 0.4); pad(tabBar, 4)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,4), VerticalAlignment = Enum.VerticalAlignment.Center }, tabBar)

local tabFrames, tabButtons = {}, {}
local contentHost = mk("Frame", { Size = UDim2.new(1,-16,1,-114), Position = UDim2.new(0,8,0,110),
    BackgroundTransparency = 1, ZIndex = 2 }, win)

local function switchTab(name)
    for k,f in pairs(tabFrames) do f.Visible = (k == name) end
    for k,b in pairs(tabButtons) do
        pcall(function()
            if k == name then tween(b, TweenInfo.new(0.15), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
            else tween(b, TweenInfo.new(0.15), {BackgroundColor3 = C.card2, TextColor3 = C.text2}) end
        end)
    end
end

local function makeScroll(parent)
    local sf = mk("ScrollingFrame", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
        BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.accent, ZIndex = 2, Visible = false }, parent or contentHost)
    pcall(function() sf.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0,6) }, sf)
    return sf
end

local TAB_COUNT = 3
local function addTab(name, label, icon)
    local btn = mk("TextButton", { Size = UDim2.new(1/TAB_COUNT, -3, 1, 0),
        BackgroundColor3 = C.card2, BorderSizePixel = 0,
        Text = (icon or "").." "..label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 3 }, tabBar)
    round(btn, 6)
    btn.MouseButton1Click:Connect(function() switchTab(name) end)
    tabButtons[name] = btn
    local sf = makeScroll(); tabFrames[name] = sf
    return sf
end

local tabShops = addTab("shops", "Магазины", "S")
local tabAutoBuy = addTab("autobuy", "Автобай", "B")
local tabAFK = addTab("afk", "АнтиАФК", "A")

local function section(parent, txt, order, col)
    local f = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(f, 8); stroke(f, C.border2, 1, 0.5)
    local bar = mk("Frame", { Size = UDim2.new(0,4,0,14), Position = UDim2.new(0,10,0.5,-7),
        BackgroundColor3 = col or C.accent, BorderSizePixel = 0, ZIndex = 4 }, f)
    round(bar, 2); grad(bar, col or C.accent, C.cyan, 90)
    mk("TextLabel", { Size = UDim2.new(1,-28,1,0), Position = UDim2.new(0,22,0,0),
        BackgroundTransparency = 1, Text = txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, f)
end

local function button(parent, label, color, cb, order, height)
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 34), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 8); stroke(b, C.border, 1, 0.3)
    if color then
        b.BackgroundColor3 = color; b.BackgroundTransparency = 0.85; b.TextColor3 = Color3.new(1,1,1)
    end
    b.MouseButton1Click:Connect(function() pcall(cb) end); return b
end

local function toggle(parent, label, init, cb, order)
    local card = mk("Frame", { Size = UDim2.new(1,0,0,38), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-72,1,0), Position = UDim2.new(0,14,0,0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local track = mk("Frame", { Size = UDim2.new(0,42,0,22), Position = UDim2.new(1,-52,0.5,-11),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(track, 11); stroke(track, C.border2, 1, 0.4)
    local knob = mk("Frame", { Size = UDim2.new(0,16,0,16), Position = UDim2.new(0,3,0.5,-8),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 5 }, track)
    round(knob, 8)
    local click = mk("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 6 }, card)
    local st = {Value = init or false}
    local function render()
        if st.Value then
            tween(track, TweenInfo.new(0.15), {BackgroundColor3 = C.green})
            tween(knob, TweenInfo.new(0.15), {Position = UDim2.new(1,-19,0.5,-8), BackgroundColor3 = Color3.new(1,1,1)})
        else
            tween(track, TweenInfo.new(0.15), {BackgroundColor3 = C.bgDeep})
            tween(knob, TweenInfo.new(0.15), {Position = UDim2.new(0,3,0.5,-8), BackgroundColor3 = C.dim})
        end
    end
    st.Set = function(v, fire) st.Value = v and true or false; render(); if fire ~= false then pcall(cb, st.Value) end end
    render(); click.MouseButton1Click:Connect(function() st.Set(not st.Value) end)
    return st
end

local function slider(parent, label, minv, maxv, def, cb, order, decimals)
    decimals = decimals or 0
    local card = mk("Frame", { Size = UDim2.new(1,0,0,46), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-90,0,14), Position = UDim2.new(0,14,0,4),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local vlbl = mk("TextLabel", { Size = UDim2.new(0,76,0,14), Position = UDim2.new(1,-90,0,4),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.cyan,
        Font = Enum.Font.GothamBlack, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 }, card)
    local track = mk("Frame", { Size = UDim2.new(1,-28,0,5), Position = UDim2.new(0,14,0,28),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(track, 3)
    local fill = mk("Frame", { Size = UDim2.new(0,0,1,0), BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, track)
    round(fill, 3)
    local knob = mk("Frame", { Size = UDim2.new(0,12,0,12), Position = UDim2.new(0,-6,0.5,-6),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 6 }, track)
    round(knob, 6)
    local db = mk("TextButton", { Size = UDim2.new(1,20,1,24), Position = UDim2.new(0,-10,0,-9),
        BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 7 }, track)
    local st = {Value = def}
    local function fmt(v)
        if decimals == 0 then return tostring(math.floor(v)) else return string.format("%."..decimals.."f", v) end
    end
    local function setX(x, fire)
        local pct = _clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1)
        local val = minv + (maxv-minv)*pct
        st.Value = val; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-6,0.5,-6)
        vlbl.Text = fmt(val); if fire ~= false then pcall(cb, val) end
    end
    local function setV(v, fire)
        v = _clamp(v or def, minv, maxv)
        local pct = (v-minv)/(maxv-minv)
        st.Value = v; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-6,0.5,-6)
        vlbl.Text = fmt(v); if fire ~= false then pcall(cb, v) end
    end
    st.Set = setV; setV(def, false)
    local dg = false
    db.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dg=true; setX(i.Position.X) end end)
    UIS.InputChanged:Connect(function(i) if dg and i.UserInputType==Enum.UserInputType.MouseMovement then setX(i.Position.X) end end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dg=false end end)
    return st
end

local function mkRowBtn(parent, text, col, cb, width)
    local b = mk("TextButton", { Size = UDim2.new(width or 1/2, -2, 1, 0), BackgroundColor3 = col, BackgroundTransparency = 0.85,
        BorderSizePixel = 0, Text = text, TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, parent)
    round(b, 7); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() pcall(cb) end); return b
end

-- TAB: МАГАЗИНЫ
local shopsOrd = 1
section(tabShops, "Сканер (откроет каждый магазин)", shopsOrd, C.neon); shopsOrd = shopsOrd + 1
local scanStatusBadge = infoBadge(tabShops, "Не сканировано", C.dim, shopsOrd); shopsOrd = shopsOrd + 1

local btnRow = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundTransparency = 1, LayoutOrder = shopsOrd, ZIndex = 3 }, tabShops)
shopsOrd = shopsOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,4), VerticalAlignment = Enum.VerticalAlignment.Center }, btnRow)

local rebuildList

local function doScan()
    scanStatusBadge.Text = "Сканирую..."
    scanStatusBadge.TextColor3 = C.cyan
    task.spawn(function()
        local n = scanAllShops()
        local sc = 0
        for _ in pairs(S.Shops) do sc = sc + 1 end
        scanStatusBadge.Text = ("OK: %d магазинов, %d товаров"):format(sc, n)
        scanStatusBadge.TextColor3 = n > 0 and C.green or C.red
        if rebuildList then rebuildList() end
    end)
end

mkRowBtn(btnRow, "Сканировать", C.accent, doScan, 0.34)
mkRowBtn(btnRow, "Всё", C.green, function()
    for id,_ in pairs(S.Items) do S.Selected[id] = true end
    saveCfg(); if rebuildList then rebuildList() end
end, 0.22)
mkRowBtn(btnRow, "Снять", C.red, function()
    S.Selected = {}; saveCfg(); if rebuildList then rebuildList() end
end, 0.22)
mkRowBtn(btnRow, "Открыть UI", C.cyan, function()
    -- скан уже открытых Gui (если игрок сам открыл магазин)
    log("сканирую все открытые Gui...", C.cyan)
    local guis = {}
    for _,o in ipairs(PG:GetChildren()) do
        if o:IsA("ScreenGui") and o.Enabled and not string.find(o.Name, "KaisarAutoBuy", 1, true) then
            table.insert(guis, o)
        end
    end
    if #guis == 0 then log("нет открытых Gui — открой магазин вручную", C.gold); return end
    local buttons = findProductButtons(guis)
    log(("кнопок: %d"):format(#buttons), C.cyan)
    if #buttons > 0 then
        local shopKey = "ui.manual"
        if not S.Shops[shopKey] then S.Shops[shopKey] = {def={name="UI", icon="M", color=C.cyan, category=shopKey}, list={}, items={}} end
        for _,b in ipairs(buttons) do
            local id = "ui|"..b.name.."|"..tostring(b.price or "0")
            if not S.Items[id] then
                S.Items[id] = {
                    id = id, name = b.name, price = b.price,
                    category = shopKey, shopName = "UI",
                    shopIcon = "M", shopColor = C.cyan,
                    kind = "ui",
                    btnName = b.btn and b.btn.Name or "?",
                    shop = nil,
                }
                table.insert(S.Shops[shopKey].items, id)
            end
        end
        if rebuildList then rebuildList() end
    end
end, 0.22)

section(tabShops, "Товары", shopsOrd, C.gold); shopsOrd = shopsOrd + 1
local shopsScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,420), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = shopsOrd, ZIndex = 3 }, tabShops)
round(shopsScroll, 8); stroke(shopsScroll, C.border, 1, 0.5); pad(shopsScroll, 5)
pcall(function() shopsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0,6) }, shopsScroll)
shopsOrd = shopsOrd + 1

rebuildList = function()
    for _,c in ipairs(shopsScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    local isEmpty = true
    for _ in pairs(S.Shops) do isEmpty = false; break end
    if isEmpty then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,60), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, shopsScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = "Нажми Сканировать\nСкрипт откроет каждый магазин и просканирует UI",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
            TextWrapped = true, ZIndex = 5 }, e)
        return
    end

    local catOrder = {"eggs", "gear", "seeds", "event", "ui.manual"}
    for _,cat in ipairs(catOrder) do
        local shop = S.Shops[cat]
        if shop then
            local isExp = S.Expanded[cat] ~= false
            S.Expanded[cat] = isExp
            local def = shop.def or {name=cat, icon="?", color=C.cyan}
            local itemsCount = #shop.items
            local cardH = isExp and (44 + (itemsCount == 0 and 30 or itemsCount*30) + 8) or 44
            local card = mk("Frame", { Size = UDim2.new(1,0,0,cardH),
                BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 4 }, shopsScroll)
            round(card, 8); stroke(card, isExp and def.color or C.border, 2, isExp and 0 or 0.5)

            local shopSel = 0
            for _,id in ipairs(shop.items) do if S.Selected[id] then shopSel = shopSel + 1 end end

            local headerBtn = mk("TextButton", { Size = UDim2.new(1,0,0,44), BackgroundColor3 = C.card2,
                BorderSizePixel = 0, Text = "", AutoButtonColor = false, Active = true, ZIndex = 5 }, card)
            round(headerBtn, 8)

            mk("TextLabel", { Size = UDim2.new(0,20,0,44), Position = UDim2.new(0,4,0,0),
                BackgroundTransparency = 1, Text = isExp and "v" or ">",
                TextColor3 = def.color, Font = Enum.Font.GothamBlack, TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, card)
            local iconBg = mk("Frame", { Size = UDim2.new(0,28,0,28), Position = UDim2.new(0,28,0,8),
                BackgroundColor3 = def.color, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 6 }, card)
            round(iconBg, 6)
            mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = def.icon or "?",
                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, iconBg)
            mk("TextLabel", { Size = UDim2.new(1,-180,0,16), Position = UDim2.new(0,66,0,8),
                BackgroundTransparency = 1, Text = ("%s  ·  %d товаров"):format(def.name or cat, itemsCount),
                TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, card)
            mk("TextLabel", { Size = UDim2.new(1,-180,0,12), Position = UDim2.new(0,66,0,26),
                BackgroundTransparency = 1, Text = ("выбрано: %d"):format(shopSel),
                TextColor3 = shopSel > 0 and C.green or C.dim,
                Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, card)

            if itemsCount > 0 then
                local allBtn = mk("TextButton", { Size = UDim2.new(0,54,0,22), Position = UDim2.new(1,-60,0,11),
                    BackgroundColor3 = C.green, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "Всё",
                    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
                    AutoButtonColor = false, Active = true, ZIndex = 7 }, card)
                round(allBtn, 5); stroke(allBtn, C.green, 1, 0.3)
                allBtn.MouseButton1Click:Connect(function()
                    pcall(function()
                        local allSel = true
                        for _,id in ipairs(shop.items) do if not S.Selected[id] then allSel = false; break end end
                        for _,id in ipairs(shop.items) do
                            if allSel then S.Selected[id] = nil else S.Selected[id] = true end
                        end
                        saveCfg(); rebuildList()
                    end)
                end)
            end

            headerBtn.MouseButton1Click:Connect(function()
                S.Expanded[cat] = not S.Expanded[cat]
                rebuildList()
            end)

            if isExp then
                local y = 48
                if itemsCount == 0 then
                    local r = mk("Frame", { Size = UDim2.new(1,-8,0,26), Position = UDim2.new(0,4,0,y),
                        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 5 }, card)
                    round(r, 5)
                    mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
                        BackgroundTransparency = 1, Text = "пусто — проверь лог",
                        TextColor3 = C.orange, Font = Enum.Font.GothamMedium, TextSize = 10,
                        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, r)
                else
                    for _,id in ipairs(shop.items) do
                        local it = S.Items[id]
                        if it then
                            local row = mk("Frame", { Size = UDim2.new(1,-8,0,28), Position = UDim2.new(0,4,0,y),
                                BackgroundColor3 = S.Selected[id] and Color3.fromRGB(30,60,40) or C.bgDeep,
                                BorderSizePixel = 0, ZIndex = 5 }, card)
                            round(row, 5)
                            stroke(row, S.Selected[id] and C.green or C.border, 1, 0.5)

                            local cb = mk("Frame", { Size = UDim2.new(0,18,0,18), Position = UDim2.new(0,6,0.5,-9),
                                BackgroundColor3 = S.Selected[id] and C.green or C.bg, BorderSizePixel = 0, ZIndex = 6 }, row)
                            round(cb, 4); stroke(cb, S.Selected[id] and C.green or C.border2, 1, 0.3)
                            if S.Selected[id] then
                                mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "v",
                                    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 12,
                                    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, cb)
                            end

                            mk("TextLabel", { Size = UDim2.new(1,-150,0,14), Position = UDim2.new(0,30,0,2),
                                BackgroundTransparency = 1, Text = it.name, TextColor3 = S.Selected[id] and C.green or C.text2,
                                Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
                                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, row)
                            local sub = it.price and ("цена: "..tostring(it.price)) or "кнопка UI"
                            mk("TextLabel", { Size = UDim2.new(1,-150,0,10), Position = UDim2.new(0,30,0,14),
                                BackgroundTransparency = 1, Text = sub, TextColor3 = def.color,
                                Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
                                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, row)

                            local buyBtn = mk("TextButton", { Size = UDim2.new(0,54,0,20), Position = UDim2.new(1,-60,0.5,-10),
                                BackgroundColor3 = C.green, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "Купить",
                                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 8,
                                AutoButtonColor = false, Active = true, ZIndex = 7 }, row)
                            round(buyBtn, 4); stroke(buyBtn, C.green, 1, 0.3)
                            buyBtn.MouseButton1Click:Connect(function()
                                pcall(function()
                                    if not it.shop then log("этот товар без магазина — открывай вручную", C.gold); return end
                                    local okB, why = buyOne(it)
                                    log(okB and ("✓ "..it.name.." — "..tostring(why)) or ("✗ "..it.name.." — "..tostring(why)), okB and C.green or C.red)
                                end)
                            end)

                            local clickArea = mk("TextButton", { Size = UDim2.new(1,-115,1,0), Position = UDim2.new(0,0,0,0),
                                BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 5 }, row)
                            clickArea.MouseButton1Click:Connect(function()
                                pcall(function()
                                    local now = not (S.Selected[id] == true)
                                    S.Selected[id] = now and true or nil
                                    saveCfg()
                                    cb.BackgroundColor3 = now and C.green or C.bg
                                    row.BackgroundColor3 = now and Color3.fromRGB(30,60,40) or C.bgDeep
                                    local lbl = cb:FindFirstChildWhichIsA("TextLabel")
                                    if now and not lbl then
                                        mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "v",
                                            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 12,
                                            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, cb)
                                    elseif not now and lbl then lbl:Destroy() end
                                end)
                            end)

                            y = y + 30
                        end
                    end
                end
            end
        end
    end
end

-- TAB: АВТОБАЙ
local abOrd = 1
section(tabAutoBuy, "Автобай", abOrd, C.green); abOrd = abOrd + 1
local abStatus = infoBadge(tabAutoBuy, "OFF", C.dim, abOrd); abOrd = abOrd + 1
local abStat = infoBadge(tabAutoBuy, "OK: 0 · FAIL: 0 · Попыток: 0", C.text2, abOrd, 22); abOrd = abOrd + 1
local abLast = infoBadge(tabAutoBuy, "-", C.dim, abOrd, 22); abOrd = abOrd + 1

local abBtnRow = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundTransparency = 1, LayoutOrder = abOrd, ZIndex = 3 }, tabAutoBuy)
abOrd = abOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,5), VerticalAlignment = Enum.VerticalAlignment.Center }, abBtnRow)

mkRowBtn(abBtnRow, "СТАРТ", C.green, function()
    local has = false
    for _ in pairs(S.Selected) do has = true; break end
    if not has then log("ничего не выбрано", C.gold); return end
    if startAutoBuy() then
        abStatus.Text = "ON"; abStatus.TextColor3 = C.green
    end
end, 0.5)
mkRowBtn(abBtnRow, "СТОП", C.red, function()
    stopAutoBuy(); abStatus.Text = "OFF"; abStatus.TextColor3 = C.dim
end, 0.5)

section(tabAutoBuy, "Настройки", abOrd, C.cyan); abOrd = abOrd + 1
slider(tabAutoBuy, "Пауза между покупками (с)", 0.1, 3, S.AutoBuyInterval, function(v)
    S.AutoBuyInterval = v; saveCfg()
end, abOrd, 2); abOrd = abOrd + 1

button(tabAutoBuy, "Сброс статистики", C.red, function()
    S.TotalBuyAttempts = 0; S.TotalBuySuccess = 0; S.TotalBuyFail = 0
    S.LastBuyName = "-"; S.LastBuyStatus = ""
    log("статистика сброшена", C.red)
end, abOrd); abOrd = abOrd + 1

section(tabAutoBuy, "Лог", abOrd, C.gold); abOrd = abOrd + 1
logLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,220), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "...", TextColor3 = C.text, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, RichText = true, LayoutOrder = abOrd, ZIndex = 3 }, tabAutoBuy)
round(logLbl, 8); stroke(logLbl, C.border, 1, 0.5); pad(logLbl, 6)
abOrd = abOrd + 1

-- TAB: АНТИАФК
local afkOrd = 1
section(tabAFK, "АнтиАФК", afkOrd, C.green); afkOrd = afkOrd + 1
local afkStatus = infoBadge(tabAFK, "OFF", C.dim, afkOrd); afkOrd = afkOrd + 1
local afkStats = infoBadge(tabAFK, "Действий: 0", C.text2, afkOrd, 22); afkOrd = afkOrd + 1

local afkBtn = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundTransparency = 1, LayoutOrder = afkOrd, ZIndex = 3 }, tabAFK)
afkOrd = afkOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,5), VerticalAlignment = Enum.VerticalAlignment.Center }, afkBtn)
mkRowBtn(afkBtn, "Старт", C.green, function()
    startAFK(); afkStatus.Text = "ON"; afkStatus.TextColor3 = C.green
end, 0.5)
mkRowBtn(afkBtn, "Стоп", C.red, function()
    stopAFK(); afkStatus.Text = "OFF"; afkStatus.TextColor3 = C.dim
end, 0.5)

slider(tabAFK, "Интервал (сек)", 3, 60, S.AntiAFKMicro, function(v)
    S.AntiAFKMicro = math.floor(v); saveCfg()
end, afkOrd); afkOrd = afkOrd + 1

miniOpen.MouseButton1Click:Connect(function()
    win.Visible = true; miniPanel.Visible = false
end)
miniPanel.Visible = false

task.spawn(function()
    while gui and gui.Parent do
        task.wait(0.3)
        pcall(function()
            local abOn = S.AutoThread ~= nil
            miniStatus.Text = ("BUY:%s · AFK:%s"):format(abOn and "ON" or "OFF", S.AntiAFK and "ON" or "OFF")
            miniStatus.TextColor3 = (abOn or S.AntiAFK) and C.green or C.dim
            miniDot.BackgroundColor3 = (abOn or S.AntiAFK) and C.green or C.red
            miniInfo.Text = abOn and ("%d/%d · %s"):format(S.TotalBuySuccess, S.TotalBuyAttempts, S.LastBuyName) or "-"

            abStatus.Text = abOn and "ON" or "OFF"
            abStatus.TextColor3 = abOn and C.green or C.dim
            abStat.Text = ("OK: %d · FAIL: %d · Попыток: %d"):format(S.TotalBuySuccess, S.TotalBuyFail, S.TotalBuyAttempts)
            abLast.Text = S.LastBuyName ~= "-" and ("%s [%s]"):format(S.LastBuyName, S.LastBuyStatus) or "-"

            afkStatus.Text = S.AntiAFK and ("ON · "..S.AFKStats.lastAction) or "OFF"
            afkStats.Text = ("Действий: %d"):format(S.AFKStats.actions)
        end)
    end
end)

switchTab("shops")
print("[AutoBuy v5] UI готов")

task.spawn(function()
    task.wait(0.5)
    if S.AntiAFK then startAFK() end
end)

log("Kaisar AutoBuy v5 готов", C.green)
log("Нажми Сканировать — скрипт откроет каждый магазин и скан UI", C.cyan)

end)

if ok then print("[Kaisar AutoBuy v5] OK")
else warn("[Kaisar AutoBuy v5] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
