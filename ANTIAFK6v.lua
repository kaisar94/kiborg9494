-- Luau, Roblox executor, client-side
-- Kaisar AutoBuy v4 — fuzzy shops, UI buttons, debug dump

print("[Kaisar AutoBuy v4] BOOT")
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

-- ═════════ МАГАЗИНЫ ═════════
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
    -- точное совпадение сначала
    for cat, def in pairs(SHOP_DEFS) do
        for _,kw in ipairs(def.keywords) do
            if c == kw then return cat, "exact" end
        end
    end
    -- потом вхождение
    for cat, def in pairs(SHOP_DEFS) do
        for _,kw in ipairs(def.keywords) do
            if string.find(c, kw, 1, true) then return cat, "contains" end
        end
    end
    return nil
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
local function fmtDist(d) if d>=1000 then return ("%.1fkm"):format(d/1000) end return ("%.0fm"):format(d) end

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
            local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
            return pp and pp.Position
        end
        return nil
    end)
    return ok2 and p or nil
end
local function makePosKey(pos)
    if not pos then return "0_0_0" end
    return string.format("%d_%d_%d", math.floor(pos.X), math.floor(pos.Y), math.floor(pos.Z))
end
local function sound(id)
    pcall(function()
        local s=Instance.new("Sound"); s.SoundId="rbxassetid://"..id
        s.Volume=0.22; s.Parent=SoundSvc; s:Play()
        task.delay(3, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967, fail=4612375236, buy=9118823103 }

local _lastTPAt = 0
local function tpTo(p)
    if not p or not getRoot() then return false end
    _lastTPAt = tick()
    local r = getRoot()
    pcall(function() r.CFrame = CFrame.new(p) end)
    task.wait(0.05)
    local r2 = getRoot()
    if r2 and (r2.Position-p).Magnitude < 10 then
        pcall(function() r2.AssemblyLinearVelocity=Vector3.zero; r2.AssemblyAngularVelocity=Vector3.zero end)
        return true
    end
    local h = getHum()
    if h then pcall(function() h:MoveTo(p) end) end
    task.wait(0.1)
    local r3 = getRoot()
    return r3 and (r3.Position-p).Magnitude < 40
end

local S = {
    Items = {},
    Selected = {},
    ByShop = {},
    Expanded = {},
    AutoBuyInterval = 0.15,
    AutoBuyLoop = false,
    AntiAFK = true,
    AntiAFKMicro = 8,
    Verbose = true,
    TotalBuyAttempts = 0,
    TotalBuySuccess = 0,
    TotalBuyFail = 0,
    LastBuyName = "-",
    LastBuyStatus = "",
    AutoThread = nil,
    AFKThread = nil,
    AFKStats = {actions=0, lastAction="-", lastOk=false},
    ScanStats = {shops=0, items=0, time=0},
    DebugLines = {},
}

local CFG = "kaisar_autobuy_v4.json"
local function loadCfg()
    if not API.readfile then return end
    local ok2,d = pcall(function() return readfile(CFG) end)
    if not ok2 or not d or d=="" then return end
    local ok3,c = pcall(function() return HttpSvc:JSONDecode(d) end)
    if ok3 and type(c)=="table" then
        if tonumber(c.AutoBuyInterval) then S.AutoBuyInterval = tonumber(c.AutoBuyInterval) end
        if c.AutoBuyLoop ~= nil then S.AutoBuyLoop = c.AutoBuyLoop == true end
        if c.AntiAFK ~= nil then S.AntiAFK = c.AntiAFK ~= false end
        if tonumber(c.AntiAFKMicro) then S.AntiAFKMicro = tonumber(c.AntiAFKMicro) end
        if c.Verbose ~= nil then S.Verbose = c.Verbose ~= false end
        if type(c.Selected)=="table" then
            for k,v in pairs(c.Selected) do if v then S.Selected[k] = true end end
        end
    end
end
local function saveCfg()
    if not API.writefile then return end
    local sel = {}
    for k,v in pairs(S.Selected) do if v then sel[k]=true end end
    local payload = {
        AutoBuyInterval = S.AutoBuyInterval,
        AutoBuyLoop = S.AutoBuyLoop,
        AntiAFK = S.AntiAFK,
        AntiAFKMicro = S.AntiAFKMicro,
        Verbose = S.Verbose,
        Selected = sel,
    }
    pcall(function() writefile(CFG, HttpSvc:JSONEncode(payload)) end)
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
print("[AutoBuy] PlayerGui OK")

for _,o in ipairs(PG:GetChildren()) do
    if o:IsA("ScreenGui") and (string.find(o.Name, "KaisarAutoBuy", 1, true)) then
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

-- ═════════ ПОИСК ШОПОВ (fuzzy + PlayerGui) ═════════
local function findShops()
    local found = {}
    local scannedSet = {}

    local function checkName(obj)
        if not obj or not obj.Name then return end
        local cat, how = detectShopCategory(obj.Name)
        if cat then
            if not found[cat] then
                found[cat] = {objs = {}, def = SHOP_DEFS[cat], paths = {}}
            end
            table.insert(found[cat].objs, obj)
            local path = tostring(obj:GetFullName())
            table.insert(found[cat].paths, {obj=obj, path=path, match=how})
        end
    end

    -- 1. Скан Workspace
    local dOk, desc = pcall(function() return WS:GetDescendants() end)
    if dOk and desc then
        for _,o in ipairs(desc) do
            pcall(checkName, o)
        end
    end

    -- 2. Скан PlayerGui (UI-шопы)
    local pgOk, pgDesc = pcall(function() return PG:GetDescendants() end)
    if pgOk and pgDesc then
        for _,o in ipairs(pgDesc) do
            pcall(checkName, o)
        end
    end

    -- 3. Скан ReplicatedStorage (некоторые шопы там)
    local rs = game:GetService("ReplicatedStorage")
    local rsOk, rsDesc = pcall(function() return rs:GetDescendants() end)
    if rsOk and rsDesc then
        for _,o in ipairs(rsDesc) do
            pcall(checkName, o)
        end
    end

    return found
end

-- ═════════ ИЗВЛЕЧЕНИЕ ТОВАРОВ ═════════
local function extractItemsFromShop(shopObj, category, def)
    local items = {}
    if not shopObj or not shopObj.Parent then return items end

    local root = getRoot()
    local myPos = root and root.Position or Vector3.zero
    local shopPos = objPos(shopObj)

    -- Собираем ВСЕ потомки
    local dOk, desc = pcall(function() return shopObj:GetDescendants() end)
    if not dOk or not desc then return items end

    for _,o in ipairs(desc) do
        pcall(function()
            local itemName = nil
            local kind = nil
            local price = nil

            if o:IsA("ProximityPrompt") and o.Enabled then
                itemName = (o.ObjectText ~= "" and o.ObjectText) or (o.Parent and o.Parent.Name) or "?"
                kind = "prompt"
            elseif o:IsA("ClickDetector") then
                if o.Enabled ~= false then
                    itemName = (o.Parent and o.Parent.Name) or "?"
                    kind = "click"
                end
            elseif o:IsA("TextButton") then
                if o.Visible ~= false and o.Text and #o.Text > 0 and #o.Text < 60 then
                    -- Отфильтровать заголовки
                    local lowTxt = string.lower(o.Text)
                    if not (string.find(lowTxt, "close", 1, true) or string.find(lowTxt, "buy", 1, true) and false
                        or string.find(lowTxt, "cancel", 1, true) or string.find(lowTxt, "back", 1, true)
                        or string.find(lowTxt, "ok", 1, true) and #o.Text < 4) then
                        itemName = o.Text
                        kind = "ui.text"
                    end
                end
            elseif o:IsA("ImageButton") then
                if o.Visible ~= false then
                    itemName = (o.Name and #o.Name > 1) and o.Name or (o.Parent and o.Parent.Name) or "?"
                    kind = "ui.image"
                end
            elseif o:IsA("ViewportFrame") then
                -- пропускаем - не товар
            end

            if not itemName or not kind then return end

            -- Позиция
            local pos = objPos(o) or objPos(o.Parent) or shopPos or myPos
            local dist = (pos - myPos).Magnitude

            -- Цена
            local parentObj = o.Parent or shopObj
            for _,attr in ipairs({"Price","Cost","Value","Amount","price","cost"}) do
                local okA,v = pcall(function() return parentObj:GetAttribute(attr) end)
                if okA and v ~= nil then price = tostring(v); break end
            end

            local idKey = kind.."|"..category.."|"..itemName.."|"..makePosKey(pos)

            table.insert(items, {
                id = idKey,
                name = itemName,
                category = category,
                shopName = def.name,
                shopIcon = def.icon,
                shopColor = def.color,
                prompt = (kind == "prompt") and o or nil,
                click = (kind == "click") and o or nil,
                button = (kind == "ui.text" or kind == "ui.image") and o or nil,
                obj = o,
                shopObj = shopObj,
                pos = pos,
                dist = dist,
                price = price,
                kind = kind,
            })
        end)
    end

    return items
end

-- ═════════ DEBUG DUMP ═════════
local function debugDump()
    S.DebugLines = {}
    local function dline(s, col)
        table.insert(S.DebugLines, {text=s, color=col or C.text2})
    end

    dline("=== DEBUG DUMP ===", C.gold)
    dline("workspace descendants: "..tostring(#workspace:GetDescendants()), C.dim)
    dline("PlayerGui descendants: "..tostring(#PG:GetDescendants()), C.dim)

    -- Ищем ВСЁ что похоже на shop
    dline("--- похожие на shop ---", C.cyan)
    local found = 0
    for _,o in ipairs(workspace:GetDescendants()) do
        pcall(function()
            if o.Name and string.find(string.lower(o.Name), "shop", 1, true) then
                dline(o:GetFullName().." ["..o.ClassName.."]", C.text2)
                found = found + 1
                if found > 30 then return end
            end
        end)
    end
    dline(("найдено похожих: %d"):format(found), C.dim)

    -- Проверяем каждый тип шопа отдельно
    for cat, def in pairs(SHOP_DEFS) do
        dline(("--- %s (%s) ---"):format(def.name, cat), def.color)
        local cnt = 0
        for _,o in ipairs(workspace:GetDescendants()) do
            pcall(function()
                local c, how = detectShopCategory(o.Name)
                if c == cat then
                    dline("  MATCH ["..how.."] "..o:GetFullName().." ["..o.ClassName.."]", def.color)
                    -- что внутри?
                    local prompts, clicks, texts, images = 0, 0, 0, 0
                    for _,d in ipairs(o:GetDescendants()) do
                        if d:IsA("ProximityPrompt") then prompts = prompts + 1
                        elseif d:IsA("ClickDetector") then clicks = clicks + 1
                        elseif d:IsA("TextButton") then texts = texts + 1
                        elseif d:IsA("ImageButton") then images = images + 1 end
                    end
                    dline(("    prompts=%d clicks=%d textBtn=%d imgBtn=%d"):format(prompts, clicks, texts, images), C.cyan)
                    cnt = cnt + 1
                end
            end)
        end
        if cnt == 0 then
            dline("  НЕ НАЙДЕН", C.red)
        end
    end

    -- Показываем в логе
    logLines = {}
    for _,l in ipairs(S.DebugLines) do
        table.insert(logLines, 1, l)
    end
    if logLbl then
        pcall(function()
            local arr = {}
            for i=1,math.min(20,#logLines) do
                local l = logLines[i]
                table.insert(arr, ('<font color="#%s">%s</font>'):format(l.color:ToHex(), l.text))
            end
            logLbl.Text = table.concat(arr, "\n")
        end)
    end
    print("[AutoBuy DEBUG]")
    for _,l in ipairs(S.DebugLines) do
        print("  "..l.text)
    end
end

-- ═════════ СКАН ═════════
local function scanShops(onProgress)
    local t0 = tick()
    S.Items = {}
    S.ByShop = {}

    log("поиск магазинов...", C.cyan)
    local found = findShops()

    local shopCount = 0
    local totalItems = 0
    for cat, info in pairs(found) do
        shopCount = shopCount + 1
        S.ByShop[cat] = {
            def = info.def,
            shopObjs = info.objs,
            items = {},
            found = #info.objs,
        }
        log(("  [%s] %d объект(ов) найдено"):format(cat, #info.objs), info.def.color)
        for _,shopObj in ipairs(info.objs) do
            if shopObj and shopObj.Parent then
                local items = extractItemsFromShop(shopObj, cat, info.def)
                for _,it in ipairs(items) do
                    if not S.Items[it.id] then
                        S.Items[it.id] = it
                        table.insert(S.ByShop[cat].items, it.id)
                        totalItems = totalItems + 1
                    end
                end
                log(("    %s: %d товаров"):format(shopObj.Name, #items), C.text2)
            end
        end
        if onProgress then pcall(onProgress, shopCount, totalItems) end
        task.wait()
    end

    -- Если магазины в PlayerGui (UI-шоп) - тоже ищем по имени
    if shopCount == 0 then
        log("не найдено в workspace, проверяю PlayerGui...", C.gold)
        local pgOk, pgDesc = pcall(function() return PG:GetDescendants() end)
        if pgOk and pgDesc then
            for _,o in ipairs(pgDesc) do
                pcall(function()
                    local cat, how = detectShopCategory(o.Name)
                    if cat then
                        if not S.ByShop[cat] then
                            S.ByShop[cat] = {def=SHOP_DEFS[cat], shopObjs={}, items={}, found=0}
                        end
                        table.insert(S.ByShop[cat].shopObjs, o)
                        S.ByShop[cat].found = S.ByShop[cat].found + 1
                        local items = extractItemsFromShop(o, cat, SHOP_DEFS[cat])
                        for _,it in ipairs(items) do
                            if not S.Items[it.id] then
                                S.Items[it.id] = it
                                table.insert(S.ByShop[cat].items, it.id)
                                totalItems = totalItems + 1
                            end
                        end
                    end
                end)
            end
        end
    end

    S.ScanStats.shops = shopCount
    S.ScanStats.items = totalItems
    S.ScanStats.time = tick() - t0
    log(("=== ИТОГ: %d магазинов, %d товаров за %.2fs ==="):format(shopCount, totalItems, S.ScanStats.time),
        totalItems > 0 and C.green or C.red)
    return totalItems
end

-- ═════════ ПОКУПКА ═════════
local function clickUIButton(btn)
    if not btn or not btn.Parent then return false end
    if not VU or not vu_ok then
        -- fallback: попробовать MouseButton1Click через VIM
        if VIM and vim_ok then
            local ok2 = pcall(function()
                local pos = btn.AbsolutePosition
                local size = btn.AbsoluteSize
                local cx = pos.X + size.X / 2
                local cy = pos.Y + size.Y / 2
                VIM:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
                task.wait(0.03)
                VIM:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
            end)
            return ok2
        end
        return false
    end
    -- VU клик по координатам кнопки
    return pcall(function()
        local pos = btn.AbsolutePosition
        local size = btn.AbsoluteSize
        local cx = pos.X + size.X / 2
        local cy = pos.Y + size.Y / 2
        VU:CaptureController()
        VU:Button1Down(Vector2.new(cx, cy))
        task.wait(0.05)
        VU:Button1Up(Vector2.new(cx, cy))
    end)
end

local function buyOne(item)
    if not item then return false, "no-item" end

    local beforeBP = countBP()
    local beforeHand = countHand()
    local beforeObj = item.obj and item.obj.Parent ~= nil
    local beforePrompt = item.prompt and item.prompt.Parent and item.prompt.Enabled

    -- 1. ProximityPrompt
    if item.prompt and item.prompt.Parent and item.prompt.Enabled and API.fireproximityprompt then
        pcall(function() fireproximityprompt(item.prompt) end)
    end

    -- 2. ClickDetector
    if item.click and item.click.Parent and API.fireclickdetector then
        pcall(function() fireclickdetector(item.click, 5) end)
    end

    -- 3. TextButton / ImageButton
    if item.button and item.button.Parent then
        pcall(function() clickUIButton(item.button) end)
    end

    task.wait(0.1)

    local afterBP = countBP()
    local afterHand = countHand()
    local afterObj = item.obj and item.obj.Parent ~= nil
    local afterPrompt = item.prompt and item.prompt.Parent and item.prompt.Enabled

    if afterBP > beforeBP then return true, "backpack+"..(afterBP-beforeBP) end
    if afterHand > beforeHand then return true, "hand+"..(afterHand-beforeHand) end
    if beforeObj and not afterObj then return true, "removed" end
    if beforePrompt and not afterPrompt then return true, "prompt-off" end

    -- 4. Hold для prompt
    if item.prompt and item.prompt.Parent and item.prompt.Enabled then
        local hd = item.prompt.HoldDuration or 0
        if hd > 0.1 then
            pcall(function() item.prompt:InputHoldBegin() end)
            task.wait(math.min(hd + 0.1, 2))
            pcall(function() item.prompt:InputHoldEnd() end)
            task.wait(0.1)
            local bp2 = countBP()
            local hand2 = countHand()
            if bp2 > beforeBP then return true, "hold-bp+"..(bp2-beforeBP) end
            if hand2 > beforeHand then return true, "hold-hand+"..(hand2-beforeHand) end
        end
    end

    return false, "no-change"
end

-- ═════════ АВТОБАЙ ═════════
local function startAutoBuy()
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    local queue = {}
    for id,v in pairs(S.Selected) do
        if v and S.Items[id] then table.insert(queue, S.Items[id]) end
    end
    if #queue == 0 then
        log("автобай: нет выбранных товаров", C.gold)
        return false
    end
    log(("автобай СТАРТ · %d товаров"):format(#queue), C.green)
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
                log(("✓ [%d/%d] %s (%s) — %s"):format(i, total, item.name, item.shopName, tostring(why)), C.green)
                sound(SFX.ok)
                S.Selected[item.id] = nil
            else
                S.TotalBuyFail = S.TotalBuyFail + 1
                S.LastBuyStatus = "FAIL "..tostring(why)
                log(("✗ [%d/%d] %s (%s) — %s"):format(i, total, item.name, item.shopName, tostring(why)), C.red)
            end
            task.wait(S.AutoBuyInterval)
        end
        log(("=== АВТОБАЙ: %d успех / %d провал ==="):format(S.TotalBuySuccess, S.TotalBuyFail), C.accent)
        saveCfg()
        S.AutoThread = nil
    end)
    return true
end

local function stopAutoBuy()
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    log("автобай остановлен", C.gold)
end

-- ═════════ АНТИ-АФК ═════════
local afkActions = {
    hum_move = function()
        local h=getHum(); if not h then return false end
        local dir=Vector3.new(math.random(-10,10)/10,0,math.random(-10,10)/10)
        if dir.Magnitude<0.1 then dir=Vector3.new(1,0,0) end
        local ok2 = pcall(function() h:Move(dir.Unit*5, false) end)
        task.wait(0.15)
        pcall(function() h:Move(Vector3.zero, false) end)
        return ok2
    end,
    hum_jump = function()
        local h=getHum(); if not h then return false end
        return pcall(function() h.Jump=true; h:ChangeState(Enum.HumanoidStateType.Jumping) end)
    end,
    vu_capture = function()
        if not VU or not vu_ok then return false end
        return pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new(0,0)) end)
    end,
    vim_hold = function()
        if not VIM or not vim_ok then return false end
        local keys={Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D}
        local k=keys[math.random(1,#keys)]
        local ok2=pcall(function() VIM:SendKeyEvent(true,k,false,game) end)
        task.wait(0.1)
        pcall(function() VIM:SendKeyEvent(false,k,false,game) end)
        return ok2
    end,
    camera_rotate = function()
        local cam = WS.CurrentCamera; if not cam then return false end
        return pcall(function()
            local orig=cam.CFrame
            cam.CFrame = orig * CFrame.Angles(0, math.rad(math.random(-20,20)), 0)
            task.wait(0.1)
            cam.CFrame = orig
        end)
    end,
}
local afkQueue = {"hum_move","vu_capture","hum_jump","vim_hold","hum_move","camera_rotate"}
local afkQIdx = 1
local function runAFKAction()
    local name = afkQueue[afkQIdx]
    afkQIdx = afkQIdx + 1
    if afkQIdx > #afkQueue then afkQIdx = 1 end
    local fn = afkActions[name]
    if not fn then return false end
    local ok2 = fn()
    S.AFKStats.actions = S.AFKStats.actions + 1
    S.AFKStats.lastAction = name
    S.AFKStats.lastOk = ok2 and true or false
    return ok2
end

local function startAntiAFK()
    if S.AFKThread then pcall(task.cancel, S.AFKThread); S.AFKThread = nil end
    S.AntiAFK = true
    S.AFKThread = task.spawn(function()
        while S.AntiAFK do
            task.wait(S.AntiAFKMicro)
            if not S.AntiAFK then break end
            pcall(runAFKAction)
        end
    end)
end
local function stopAntiAFK()
    S.AntiAFK = false
    if S.AFKThread then pcall(task.cancel, S.AFKThread); S.AFKThread = nil end
end

-- ═════════ UI ═════════
local gui = Instance.new("ScreenGui")
gui.Name = "KaisarAutoBuyV4"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
pcall(function() gui.ZIndexBehavior = Enum.ZIndexBehavior.Global end)
pcall(function() gui.IgnoreGuiInset = true end)
gui.Parent = PG
print("[AutoBuy] ScreenGui создан")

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
    BackgroundTransparency = 1, Text = "Kaisar AutoBuy",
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

local glow = mk("Frame", { Size = UDim2.new(1,24,1,24), Position = UDim2.new(0,-12,0,-12),
    BackgroundColor3 = C.accent, BackgroundTransparency = 0.92, BorderSizePixel = 0, ZIndex = 0 }, gui)
round(glow, 20)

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
local titleL = mk("TextLabel", { Size = UDim2.new(0,340,0,20), Position = UDim2.new(0,58,0,8),
    BackgroundTransparency = 1, Text = "AUTO BUY · 4 SHOPS",
    TextColor3 = C.text, Font = Enum.Font.GothamBlack, TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)
local tg = Instance.new("UIGradient")
tg.Color = ColorSequence.new({ColorSequenceKeypoint.new(0,C.text),ColorSequenceKeypoint.new(0.5,C.neon),ColorSequenceKeypoint.new(1,C.cyan)})
tg.Parent = titleL
local verBadge = mk("TextLabel", { Size = UDim2.new(0,40,0,14), Position = UDim2.new(0,196,0,12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v4",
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
    saveCfg(); stopAutoBuy(); stopAntiAFK(); gui:Destroy()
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

local function section(parent, txt, icon, order, col)
    local f = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(f, 8); stroke(f, C.border2, 1, 0.5)
    local bar = mk("Frame", { Size = UDim2.new(0,4,0,14), Position = UDim2.new(0,10,0.5,-7),
        BackgroundColor3 = col or C.accent, BorderSizePixel = 0, ZIndex = 4 }, f)
    round(bar, 2); grad(bar, col or C.accent, C.cyan, 90)
    mk("TextLabel", { Size = UDim2.new(1,-28,1,0), Position = UDim2.new(0,22,0,0),
        BackgroundTransparency = 1, Text = (icon and icon.."  " or "")..txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, f)
end

local function button(parent, label, color, cb, order, height)
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 34), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 8); stroke(b, C.border, 1, 0.3)
    if color then
        b.BackgroundColor3 = color; b.BackgroundTransparency = 0.85; b.TextColor3 = Color3.new(1,1,1)
        local g = mk("Frame", { Size = UDim2.new(1,0,1,0), BackgroundColor3 = color,
            BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 2 }, b)
        round(g, 8); grad(g, color, C.accent2, 0)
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
    round(track, 11); local trSt = stroke(track, C.border2, 1, 0.4)
    local knob = mk("Frame", { Size = UDim2.new(0,16,0,16), Position = UDim2.new(0,3,0.5,-8),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 5 }, track)
    round(knob, 8)
    local click = mk("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 6 }, card)
    local st = {Value = init or false}
    local function render()
        if st.Value then
            tween(track, TweenInfo.new(0.15), {BackgroundColor3 = C.green})
            tween(knob, TweenInfo.new(0.15), {Position = UDim2.new(1,-19,0.5,-8), BackgroundColor3 = Color3.new(1,1,1)})
            pcall(function() tween(trSt, TweenInfo.new(0.15), {Color = C.green}) end)
        else
            tween(track, TweenInfo.new(0.15), {BackgroundColor3 = C.bgDeep})
            tween(knob, TweenInfo.new(0.15), {Position = UDim2.new(0,3,0.5,-8), BackgroundColor3 = C.dim})
            pcall(function() tween(trSt, TweenInfo.new(0.15), {Color = C.border2}) end)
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
    round(fill, 3); grad(fill, C.accent, C.cyan, 0)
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

-- ═════════ TAB: МАГАЗИНЫ ═════════
local shopsOrd = 1
section(tabShops, "Сканер", "S", shopsOrd, C.neon); shopsOrd = shopsOrd + 1

local scanStatusBadge = infoBadge(tabShops, "Не сканировано", C.dim, shopsOrd); shopsOrd = shopsOrd + 1

local btnScanRow = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundTransparency = 1, LayoutOrder = shopsOrd, ZIndex = 3 }, tabShops)
shopsOrd = shopsOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,4), VerticalAlignment = Enum.VerticalAlignment.Center }, btnScanRow)

local rebuildShopList

local function doScanUI()
    scanStatusBadge.Text = "Сканирую..."
    scanStatusBadge.TextColor3 = C.cyan
    task.spawn(function()
        local n = scanShops(function(shopsDone, itemsTotal)
            if scanStatusBadge then
                scanStatusBadge.Text = ("%d шопов · %d товаров"):format(shopsDone, itemsTotal)
            end
        end)
        local sc = 0
        for _ in pairs(S.ByShop) do sc = sc + 1 end
        scanStatusBadge.Text = ("OK: %d шопов, %d товаров"):format(sc, n)
        scanStatusBadge.TextColor3 = n > 0 and C.green or C.red
        if rebuildShopList then rebuildShopList() end
    end)
end

mkRowBtn(btnScanRow, "Сканировать", C.accent, doScanUI, 0.34)
mkRowBtn(btnScanRow, "Выбрать всё", C.green, function()
    for _,cat in pairs(S.ByShop) do
        for _,itemId in ipairs(cat.items) do
            S.Selected[itemId] = true
        end
    end
    saveCfg()
    if rebuildShopList then rebuildShopList() end
end, 0.22)
mkRowBtn(btnScanRow, "Снять", C.red, function()
    S.Selected = {}
    saveCfg()
    if rebuildShopList then rebuildShopList() end
end, 0.22)
mkRowBtn(btnScanRow, "DEBUG", C.orange, function()
    debugDump()
end, 0.22)

section(tabShops, "Товары", "B", shopsOrd, C.gold); shopsOrd = shopsOrd + 1

local shopsScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,420), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = shopsOrd, ZIndex = 3 }, tabShops)
round(shopsScroll, 8); stroke(shopsScroll, C.border, 1, 0.5); pad(shopsScroll, 5)
pcall(function() shopsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0,6) }, shopsScroll)
shopsOrd = shopsOrd + 1

rebuildShopList = function()
    for _,c in ipairs(shopsScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end

    local isEmpty = true
    for _ in pairs(S.ByShop) do isEmpty = false; break end
    if isEmpty then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,60), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, shopsScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = "Пусто. Нажми Сканировать\nЕсли не работает — нажми DEBUG",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
            TextWrapped = true, ZIndex = 5 }, e)
        return
    end

    local catOrder = {"eggs", "gear", "seeds", "event"}
    for _,cat in ipairs(catOrder) do
        local shop = S.ByShop[cat]
        if shop then
            local isExp = S.Expanded[cat] ~= false
            S.Expanded[cat] = isExp
            local def = shop.def
            local itemsCount = #shop.items
            local isEmptyShop = itemsCount == 0

            local cardH = isExp and (44 + (isEmptyShop and 30 or itemsCount*30) + 8) or 44
            local card = mk("Frame", { Size = UDim2.new(1,0,0,cardH),
                BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 4 }, shopsScroll)
            round(card, 8); stroke(card, isExp and def.color or C.border, 2, isExp and 0 or 0.5)

            local shopSelected = 0
            for _,itemId in ipairs(shop.items) do
                if S.Selected[itemId] then shopSelected = shopSelected + 1 end
            end

            local headerBtn = mk("TextButton", { Size = UDim2.new(1,0,0,44), BackgroundColor3 = C.card2,
                BorderSizePixel = 0, Text = "", AutoButtonColor = false, Active = true, ZIndex = 5 }, card)
            round(headerBtn, 8)

            local arrow = mk("TextLabel", { Size = UDim2.new(0,20,0,44), Position = UDim2.new(0,4,0,0),
                BackgroundTransparency = 1, Text = isExp and "v" or ">",
                TextColor3 = def.color, Font = Enum.Font.GothamBlack, TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, card)
            local shopIcon = mk("Frame", { Size = UDim2.new(0,28,0,28), Position = UDim2.new(0,28,0,8),
                BackgroundColor3 = def.color, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 6 }, card)
            round(shopIcon, 6)
            mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = def.icon,
                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, shopIcon)

            local headerInfo = ("%s  ·  %d товаров"):format(def.name, itemsCount)
            if isEmptyShop then headerInfo = headerInfo.."  (пусто)" end
            mk("TextLabel", { Size = UDim2.new(1,-180,0,16), Position = UDim2.new(0,66,0,8),
                BackgroundTransparency = 1, Text = headerInfo, TextColor3 = C.text,
                Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, card)
            mk("TextLabel", { Size = UDim2.new(1,-180,0,12), Position = UDim2.new(0,66,0,26),
                BackgroundTransparency = 1, Text = ("найдено объектов: %d · выбрано: %d"):format(shop.found or 0, shopSelected),
                TextColor3 = shopSelected > 0 and C.green or C.dim,
                Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, card)

            if not isEmptyShop then
                local selAllBtn = mk("TextButton", { Size = UDim2.new(0,54,0,22), Position = UDim2.new(1,-60,0,11),
                    BackgroundColor3 = C.green, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "Всё",
                    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
                    AutoButtonColor = false, Active = true, ZIndex = 7 }, card)
                round(selAllBtn, 5); stroke(selAllBtn, C.green, 1, 0.3)
                selAllBtn.MouseButton1Click:Connect(function()
                    pcall(function()
                        local allSel = true
                        for _,itemId in ipairs(shop.items) do
                            if not S.Selected[itemId] then allSel = false; break end
                        end
                        for _,itemId in ipairs(shop.items) do
                            if allSel then S.Selected[itemId] = nil else S.Selected[itemId] = true end
                        end
                        saveCfg(); rebuildShopList()
                    end)
                end)
            end

            headerBtn.MouseButton1Click:Connect(function()
                S.Expanded[cat] = not S.Expanded[cat]
                rebuildShopList()
            end)

            if isExp then
                local y = 48
                if isEmptyShop then
                    local row = mk("Frame", { Size = UDim2.new(1,-8,0,26), Position = UDim2.new(0,4,0,y),
                        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 5 }, card)
                    round(row, 5)
                    mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
                        BackgroundTransparency = 1, Text = "пусто — нажми DEBUG и покажи что нашлось",
                        TextColor3 = C.orange, Font = Enum.Font.GothamMedium, TextSize = 10,
                        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, row)
                    y = y + 30
                else
                    for _,itemId in ipairs(shop.items) do
                        local it = S.Items[itemId]
                        if it then
                            local row = mk("Frame", { Size = UDim2.new(1,-8,0,28), Position = UDim2.new(0,4,0,y),
                                BackgroundColor3 = S.Selected[itemId] and Color3.fromRGB(30,60,40) or C.bgDeep,
                                BorderSizePixel = 0, ZIndex = 5 }, card)
                            round(row, 5)
                            local rowStroke = stroke(row, S.Selected[itemId] and C.green or C.border, 1, 0.5)

                            local cb = mk("Frame", { Size = UDim2.new(0,18,0,18), Position = UDim2.new(0,6,0.5,-9),
                                BackgroundColor3 = S.Selected[itemId] and C.green or C.bg, BorderSizePixel = 0, ZIndex = 6 }, row)
                            round(cb, 4); stroke(cb, S.Selected[itemId] and C.green or C.border2, 1, 0.3)
                            if S.Selected[itemId] then
                                mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "v",
                                    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 12,
                                    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, cb)
                            end

                            mk("TextLabel", { Size = UDim2.new(1,-150,0,14), Position = UDim2.new(0,30,0,2),
                                BackgroundTransparency = 1, Text = it.name, TextColor3 = S.Selected[itemId] and C.green or C.text2,
                                Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
                                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, row)
                            mk("TextLabel", { Size = UDim2.new(1,-150,0,10), Position = UDim2.new(0,30,0,14),
                                BackgroundTransparency = 1, Text = ("%s · %s"):format(it.kind, fmtDist(it.dist)),
                                TextColor3 = def.color, Font = Enum.Font.GothamMedium, TextSize = 9,
                                TextXAlignment = Enum.TextXAlignment.Left,
                                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, row)

                            local buyBtn = mk("TextButton", { Size = UDim2.new(0,54,0,20), Position = UDim2.new(1,-60,0.5,-10),
                                BackgroundColor3 = C.green, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "Купить",
                                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 8,
                                AutoButtonColor = false, Active = true, ZIndex = 7 }, row)
                            round(buyBtn, 4); stroke(buyBtn, C.green, 1, 0.3)
                            buyBtn.MouseButton1Click:Connect(function()
                                pcall(function()
                                    local okB, why = buyOne(it)
                                    if okB then log(("✓ %s — %s"):format(it.name, tostring(why)), C.green)
                                    else log(("✗ %s — %s"):format(it.name, tostring(why)), C.red) end
                                end)
                            end)

                            local clickArea = mk("TextButton", { Size = UDim2.new(1,-115,1,0), Position = UDim2.new(0,0,0,0),
                                BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 5 }, row)
                            clickArea.MouseButton1Click:Connect(function()
                                pcall(function()
                                    local nowSel = not (S.Selected[itemId] == true)
                                    S.Selected[itemId] = nowSel and true or nil
                                    saveCfg()
                                    cb.BackgroundColor3 = nowSel and C.green or C.bg
                                    row.BackgroundColor3 = nowSel and Color3.fromRGB(30,60,40) or C.bgDeep
                                    rowStroke.Color = nowSel and C.green or C.border
                                    local lbl = cb:FindFirstChildWhichIsA("TextLabel")
                                    if nowSel and not lbl then
                                        mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "v",
                                            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 12,
                                            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, cb)
                                    elseif not nowSel and lbl then
                                        lbl:Destroy()
                                    end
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

-- ═════════ TAB: АВТОБАЙ ═════════
local abOrd = 1
section(tabAutoBuy, "Автобай", "B", abOrd, C.green); abOrd = abOrd + 1

local abStatusBadge = infoBadge(tabAutoBuy, "OFF", C.dim, abOrd); abOrd = abOrd + 1
local abStatBadge = infoBadge(tabAutoBuy, "OK: 0 · FAIL: 0 · Попыток: 0", C.text2, abOrd, 22); abOrd = abOrd + 1
local abLastBadge = infoBadge(tabAutoBuy, "-", C.dim, abOrd, 22); abOrd = abOrd + 1

local abBtnRow = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundTransparency = 1, LayoutOrder = abOrd, ZIndex = 3 }, tabAutoBuy)
abOrd = abOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,5), VerticalAlignment = Enum.VerticalAlignment.Center }, abBtnRow)

mkRowBtn(abBtnRow, "СТАРТ", C.green, function()
    local hasSelected = false
    for _ in pairs(S.Selected) do hasSelected = true; break end
    if not hasSelected then log("ничего не выбрано — иди в Магазины", C.gold); return end
    local okStart = startAutoBuy()
    if okStart then
        abStatusBadge.Text = "ON"
        abStatusBadge.TextColor3 = C.green
        local s = abStatusBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.green end
    end
end, 0.5)

mkRowBtn(abBtnRow, "СТОП", C.red, function()
    stopAutoBuy()
    abStatusBadge.Text = "OFF"
    abStatusBadge.TextColor3 = C.dim
    local s = abStatusBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.dim end
end, 0.5)

section(tabAutoBuy, "Настройки", "S", abOrd, C.cyan); abOrd = abOrd + 1

slider(tabAutoBuy, "Пауза между покупками (с)", 0.05, 3, S.AutoBuyInterval, function(v)
    S.AutoBuyInterval = v; saveCfg()
end, abOrd, 2); abOrd = abOrd + 1

toggle(tabAutoBuy, "Цикличный режим", S.AutoBuyLoop, function(on)
    S.AutoBuyLoop = on; saveCfg()
end, abOrd); abOrd = abOrd + 1

button(tabAutoBuy, "Сбросить статистику", C.red, function()
    S.TotalBuyAttempts = 0; S.TotalBuySuccess = 0; S.TotalBuyFail = 0
    S.LastBuyName = "-"; S.LastBuyStatus = ""
    abStatBadge.Text = "OK: 0 · FAIL: 0 · Попыток: 0"
    abLastBadge.Text = "-"
    log("статистика сброшена", C.red)
end, abOrd); abOrd = abOrd + 1

section(tabAutoBuy, "Лог", "L", abOrd, C.gold); abOrd = abOrd + 1
logLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,220), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "...", TextColor3 = C.text, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, RichText = true, LayoutOrder = abOrd, ZIndex = 3 }, tabAutoBuy)
round(logLbl, 8); stroke(logLbl, C.border, 1, 0.5); pad(logLbl, 6)
abOrd = abOrd + 1

-- ═════════ TAB: АНТИАФК ═════════
local afkOrd = 1
section(tabAFK, "АнтиАФК", "A", afkOrd, C.green); afkOrd = afkOrd + 1

local afkStatusBadge = infoBadge(tabAFK, "OFF", C.dim, afkOrd); afkOrd = afkOrd + 1
local afkDiagBadge = infoBadge(tabAFK,
    ("VU: %s · VIM: %s"):format(vu_ok and "OK" or "no", vim_ok and "OK" or "no"),
    (vu_ok or vim_ok) and C.cyan or C.orange, afkOrd, 22); afkOrd = afkOrd + 1
local afkStatsBadge = infoBadge(tabAFK, "Действий: 0", C.text2, afkOrd, 22); afkOrd = afkOrd + 1

local afkBtnRow = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundTransparency = 1, LayoutOrder = afkOrd, ZIndex = 3 }, tabAFK)
afkOrd = afkOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,5), VerticalAlignment = Enum.VerticalAlignment.Center }, afkBtnRow)

mkRowBtn(afkBtnRow, "Старт", C.green, function()
    startAntiAFK()
    afkStatusBadge.Text = "ON"
    afkStatusBadge.TextColor3 = C.green
    local s = afkStatusBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.green end
end, 0.33)
mkRowBtn(afkBtnRow, "Стоп", C.red, function()
    stopAntiAFK()
    afkStatusBadge.Text = "OFF"
    afkStatusBadge.TextColor3 = C.dim
    local s = afkStatusBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.dim end
end, 0.33)
mkRowBtn(afkBtnRow, "Триггер", C.cyan, function()
    runAFKAction()
end, 0.33)

section(tabAFK, "Интервал", "T", afkOrd, C.cyan); afkOrd = afkOrd + 1
slider(tabAFK, "Интервал (сек)", 3, 60, S.AntiAFKMicro, function(v)
    S.AntiAFKMicro = math.floor(v); saveCfg()
end, afkOrd); afkOrd = afkOrd + 1

miniOpen.MouseButton1Click:Connect(function()
    win.Visible = true; miniPanel.Visible = false
end)
miniPanel.Visible = false

task.spawn(function()
    while gui and gui.Parent do
        task.wait(0.2)
        pcall(function()
            local abOn = S.AutoThread ~= nil
            local afkOn = S.AntiAFK
            miniStatus.Text = ("BUY:%s · AFK:%s"):format(abOn and "ON" or "OFF", afkOn and "ON" or "OFF")
            miniStatus.TextColor3 = (abOn or afkOn) and C.green or C.dim
            miniDot.BackgroundColor3 = (abOn or afkOn) and C.green or C.red
            if abOn then
                miniInfo.Text = ("%d OK / %d FAIL · %s"):format(S.TotalBuySuccess, S.TotalBuyFail, S.LastBuyName)
            elseif afkOn then
                miniInfo.Text = ("AFK %d · %s"):format(S.AFKStats.actions, S.AFKStats.lastAction)
            else
                miniInfo.Text = "-"
            end

            abStatusBadge.Text = abOn and ("ON · "..S.TotalBuyAttempts.." попыток") or "OFF"
            abStatusBadge.TextColor3 = abOn and C.green or C.dim
            abStatBadge.Text = ("OK: %d · FAIL: %d · Попыток: %d"):format(S.TotalBuySuccess, S.TotalBuyFail, S.TotalBuyAttempts)
            abLastBadge.Text = S.LastBuyName ~= "-" and ("%s [%s]"):format(S.LastBuyName, S.LastBuyStatus) or "-"

            afkStatusBadge.Text = afkOn and ("ON · "..S.AFKStats.lastAction) or "OFF"
            afkStatusBadge.TextColor3 = afkOn and C.green or C.dim
            afkStatsBadge.Text = ("Действий: %d · %s"):format(S.AFKStats.actions, S.AFKStats.lastAction)
        end)
    end
end)

switchTab("shops")
print("[AutoBuy] UI готов")

task.spawn(function()
    task.wait(0.5)
    log("автоскан магазинов...", C.cyan)
    local n = scanShops()
    local sc = 0
    for _ in pairs(S.ByShop) do sc = sc + 1 end
    if scanStatusBadge then
        scanStatusBadge.Text = ("OK: %d шопов, %d товаров"):format(sc, n)
        scanStatusBadge.TextColor3 = n > 0 and C.green or C.red
    end
    rebuildShopList()

    if S.AntiAFK then
        startAntiAFK()
    end
end)

log("Kaisar AutoBuy v4 готов", C.green)

end)

if ok then print("[Kaisar AutoBuy v4] OK")
else warn("[Kaisar AutoBuy v4] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
