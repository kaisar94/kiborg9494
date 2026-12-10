-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar AutoBuy + AntiAFK v1 — скан магазинов, выбор товаров, автобай, анти-афк

print("[Kaisar AutoBuy+AntiAFK] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local WS = workspace
local LP = Players.LocalPlayer

local VIM = nil; do local ok2,s = pcall(function() return game:GetService("VirtualInputManager") end); if ok2 and s then VIM = s end end
local VU = nil; do local ok2,s = pcall(function() return game:GetService("VirtualUser") end); if ok2 and s then VU = s end end
local vim_ok = VIM and pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.A, false, game) end) or false
local vu_ok = VU and pcall(function() VU:CaptureController() end) or false

local API = {
    fireclickdetector = type(fireclickdetector) == "function",
    firetouchinterest = type(firetouchinterest) == "function",
    fireproximityprompt = type(fireproximityprompt) == "function",
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
}

-- ═════════ ЦВЕТА ═════════
local C = {
    bg=Color3.fromRGB(10,10,14), bgDeep=Color3.fromRGB(6,6,10), card=Color3.fromRGB(20,20,28),
    card2=Color3.fromRGB(28,28,40), hover=Color3.fromRGB(46,46,66),
    accent=Color3.fromRGB(168,85,247), accent2=Color3.fromRGB(99,102,241), neon=Color3.fromRGB(217,70,239),
    cyan=Color3.fromRGB(34,211,238), green=Color3.fromRGB(34,197,94), red=Color3.fromRGB(239,68,68),
    gold=Color3.fromRGB(250,204,21), orange=Color3.fromRGB(251,146,60),
    text=Color3.fromRGB(240,240,248), text2=Color3.fromRGB(180,180,200),
    dim=Color3.fromRGB(120,120,140), border=Color3.fromRGB(48,48,68), border2=Color3.fromRGB(64,64,92),
}

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k,v in pairs(props) do pcall(function() o[k]=v end) end
    o.Parent = parent; return o
end
local function round(o,r) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r or 8); c.Parent=o; return c end
local function stroke(o,col,th,tr)
    local s=Instance.new("UIStroke"); s.Color=col or C.border; s.Thickness=th or 1
    s.Transparency=tr or 0; s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; s.Parent=o; return s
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
local function objPos(o)
    local ok2,p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        return pp and pp.Position
    end)
    return ok2 and p or nil
end
local function sound(id)
    pcall(function()
        local s=Instance.new("Sound"); s.SoundId="rbxassetid://"..id
        s.Volume=0.22; s.Parent=SoundSvc; s:Play()
        task.delay(4, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967, fail=4612375236, tp=6895079853, buy=9118823103 }

-- ═════════ УТИЛИТЫ ═════════
local function isShopString(s)
    if type(s)~="string" then return false end
    local l = string.lower(s)
    for _,kw in ipairs({"shop","store","market","buy","purchase","купить","магаз","price","cost","$","coin","gold"}) do
        if string.find(l, kw, 1, true) then return true end
    end
    return false
end

-- ═════════ COOLDOWN TP ═════════
local _lastTPAt = 0
local function canTP() return tick() - _lastTPAt >= 0.08 end
local function markTP() _lastTPAt = tick() end

local function tpTo(p)
    if not p or not getRoot() then return false end
    markTP()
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
    task.wait(0.15)
    local r3 = getRoot()
    return r3 and (r3.Position-p).Magnitude < 40
end

-- ═════════ СОСТОЯНИЕ ═════════
local S = {
    SpawnPos = nil,
    Items = {},         -- {id, name, action, price, kind, pos, obj, prompt, shopName, shopKey, dist}
    Selected = {},      -- [itemId] = true
    Shops = {},         -- {[shopKey] = {name=, items={itemId...}}}
    Expanded = {},      -- [shopKey] = true/false
    ShopFilter = "",    -- текстовый фильтр магазинов
    ScanRange = 5e8,
    AutoBuy = false,
    AutoBuyInterval = 1.0,
    AutoBuyLoop = false,
    AutoBuyTP = true,
    AntiAFK = true,
    AntiAFKMicro = 8,
    Verbose = true,
    // Stats
    TotalBuyAttempts = 0,
    TotalBuySuccess = 0,
    TotalBuyFail = 0,
    LastBuyName = "—",
    LastBuyStatus = "",
    AutoThread = nil,
    AFKThread = nil,
    ScanStats = {shops=0, items=0, time=0},
    AFKStats = {actions=0, lastAction="—", lastOk=false},
    TPBackOnFail = true,
}

-- Load/save
local CFG = "kaisar_autobuy.json"
local function loadCfg()
    if not API.readfile then return end
    local ok2,d = pcall(function() return readfile(CFG) end)
    if not ok2 or not d or d=="" then return end
    local ok3,c = pcall(function() return HttpSvc:JSONDecode(d) end)
    if ok3 and type(c)=="table" then
        S.AutoBuyInterval = tonumber(c.AutoBuyInterval) or S.AutoBuyInterval
        S.AutoBuyLoop = c.AutoBuyLoop == true
        S.AutoBuyTP = c.AutoBuyTP ~= false
        S.AntiAFK = c.AntiAFK ~= false
        S.AntiAFKMicro = tonumber(c.AntiAFKMicro) or S.AntiAFKMicro
        S.Verbose = c.Verbose ~= false
        S.ScanRange = tonumber(c.ScanRange) or S.ScanRange
        if type(c.Selected)=="table" then
            for k,v in pairs(c.Selected) do if v then S.Selected[k] = true end end
        end
        if c.SpawnPos then pcall(function() S.SpawnPos = Vector3.new(c.SpawnPos.X,c.SpawnPos.Y,c.SpawnPos.Z) end) end
    end
end
local function saveCfg()
    if not API.writefile then return end
    local sel = {}
    for k,v in pairs(S.Selected) do if v then sel[k]=true end end
    local payload = {
        AutoBuyInterval = S.AutoBuyInterval,
        AutoBuyLoop = S.AutoBuyLoop,
        AutoBuyTP = S.AutoBuyTP,
        AntiAFK = S.AntiAFK,
        AntiAFKMicro = S.AntiAFKMicro,
        Verbose = S.Verbose,
        ScanRange = S.ScanRange,
        Selected = sel,
        SpawnPos = S.SpawnPos and {X=S.SpawnPos.X, Y=S.SpawnPos.Y, Z=S.SpawnPos.Z} or nil,
    }
    pcall(function() writefile(CFG, HttpSvc:JSONEncode(payload)) end)
end
loadCfg()

-- ═════════ PlayerGui ═════════
local PG
do
    local t0 = tick()
    while tick()-t0 < 15 do
        local ok2,p = pcall(function() return LP:FindFirstChildOfClass("PlayerGui") end)
        if ok2 and p then PG = p; break end
        task.wait(0.1)
    end
end
if not PG then warn("[AutoBuy] нет PlayerGui"); return end

for _,o in ipairs(PG:GetChildren()) do
    if o:IsA("ScreenGui") and o.Name:match("^KaisarAutoBuy") then pcall(function() o:Destroy() end) end
end

-- ═════════ LOG ═════════
local logLines, logLbl = {}, nil
local function log(msg, color)
    table.insert(logLines, 1, {text=tostring(msg), color=color or C.text2})
    if #logLines > 40 then table.remove(logLines) end
    if logLbl then
        pcall(function()
            local arr = {}
            for i=1,math.min(8,#logLines) do
                local l = logLines[i]
                table.insert(arr, ('<font color="#%s">%s</font>'):format(l.color:ToHex(), l.text))
            end
            logLbl.Text = table.concat(arr, "\n")
        end)
    end
    print("[AutoBuy] "..tostring(msg))
end

local function notify(text, color)
    log(text, color)
end

-- ═════════ ОПРЕДЕЛЕНИЕ МАГАЗИНА ═════════
local function detectShopAncestor(prompt)
    -- Ищем вверх по дереву Model с "магазинным" именем, до Workspace
    local cur = prompt.Parent
    local levelsUp = 0
    local best = nil
    while cur and cur ~= WS and levelsUp < 6 do
        if cur:IsA("Model") or cur:IsA("Folder") then
            if isShopString(cur.Name) then return cur end
            if not best then best = cur end
        end
        cur = cur.Parent
        levelsUp = levelsUp + 1
    end
    -- Fallback: 2 уровня над prompt
    local p1 = prompt.Parent
    local p2 = p1 and p1.Parent
    local p3 = p2 and p2.Parent
    if p3 and p3 ~= WS and (p3:IsA("Model") or p3:IsA("Folder")) then return p3 end
    if p2 and p2 ~= WS and (p2:IsA("Model") or p2:IsA("Folder")) then return p2 end
    return best or (p1 and p1.Parent)
end

-- ═════════ СКАН ═════════
local function scanAll(onProgress)
    local t0 = tick()
    S.Items = {}
    S.Shops = {}
    local desc_ok, desc = pcall(function() return WS:GetDescendants() end)
    if not desc_ok or not desc then return 0 end
    local total = #desc
    local myChar = LP.Character
    local myBP = getBP()
    local root = getRoot()
    local myPos = root and root.Position or Vector3.zero

    local byPromptId = {}

    for i=1,total do
        local o = desc[i]
        pcall(function()
            if o == WS then return end
            if myChar and o:IsDescendantOf(myChar) then return end
            if myBP and o:IsDescendantOf(myBP) then return end
            if not o:IsA("ProximityPrompt") then return end
            if not o.Enabled then return end

            local action = o.ActionText or ""
            local objName = o.ObjectText or o.Parent and o.Parent.Name or "?"
            local parentName = o.Parent and o.Parent.Name or "?"

            -- Определяем цену (если есть)
            local price = nil
            local obj = o.Parent
            if obj then
                -- attribute
                for _,attr in ipairs({"Price","Cost","Value","Amount"}) do
                    local okA,v = pcall(function() return obj:GetAttribute(attr) end)
                    if okA and v ~= nil then price = tostring(v); break end
                end
                -- TextLabel со словом price
                if not price then
                    for _,d in ipairs(obj:GetDescendants()) do
                        if d:IsA("TextLabel") and isShopString(d.Name) then
                            price = d.Text; break
                        end
                    end
                end
            end

            local pos = objPos(obj)
            if not pos then return end
            local dist = (pos - myPos).Magnitude
            if dist > S.ScanRange then return end

            local promptId = tostring(o:GetDebugId(0))
            if byPromptId[promptId] then return end
            byPromptId[promptId] = true

            local shopAnc = detectShopAncestor(o)
            local shopName = shopAnc and shopAnc.Name or "Прочее"
            local shopKey = shopAnc and tostring(shopAnc:GetDebugId(0)) or ("other_"..string.gsub(parentName, "%W", ""))

            local item = {
                id = promptId,
                name = objName,
                action = action,
                price = price,
                prompt = o,
                obj = obj,
                pos = pos,
                dist = dist,
                shopName = shopName,
                shopKey = shopKey,
                parentName = parentName,
            }
            table.insert(S.Items, item)

            if not S.Shops[shopKey] then
                S.Shops[shopKey] = {name = shopName, key = shopKey, items = {}, obj = shopAnc}
            end
            table.insert(S.Shops[shopKey].items, item)
        end)
        if i % 500 == 0 then
            if onProgress then pcall(onProgress, i, total) end
            task.wait()
        end
    end

    table.sort(S.Items, function(a,b) return a.dist < b.dist end)
    for _,shop in pairs(S.Shops) do
        table.sort(shop.items, function(a,b) return a.dist < b.dist end)
    end

    S.ScanStats.shops = 0
    for _ in pairs(S.Shops) do S.ScanStats.shops = S.ScanStats.shops + 1 end
    S.ScanStats.items = #S.Items
    S.ScanStats.time = tick() - t0
    if onProgress then pcall(onProgress, total, total) end
    return #S.Items
end

-- ═════════ ПОКУПКА ОДНОГО ТОВАРА ═════════
local function buyOne(item, tpBefore)
    if not item or not item.prompt then return false, "no-prompt" end
    if not item.prompt.Parent then return false, "gone" end
    if not item.prompt.Enabled then return false, "disabled" end

    -- Snapshot
    local beforeBP = 0
    local bp = getBP()
    if bp then for _,c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then beforeBP=beforeBP+1 end end end
    local beforeHand = 0
    local ch = LP.Character
    if ch then for _,c in ipairs(ch:GetChildren()) do if c:IsA("Tool") then beforeHand=beforeHand+1 end end end
    local beforeObj = item.obj and item.obj.Parent ~= nil

    -- TP if needed
    if tpBefore and S.SpawnPos and item.pos then
        local dist = 99999
        local r = getRoot()
        if r then dist = (r.Position - item.pos).Magnitude end
        if dist > 15 then
            tpTo(item.pos + Vector3.new(0, 2, 0))
            task.wait(0.08)
        end
    end

    -- Buy attempt
    local okBuy = false
    -- 1) fireproximityprompt
    if API.fireproximityprompt then
        okBuy = pcall(function() fireproximityprompt(item.prompt) end)
    end
    task.wait(0.15)

    -- 2) If prompt has hold, do InputHoldBegin/End
    if item.prompt.Parent and item.prompt.Enabled then
        local hd = item.prompt.HoldDuration or 0
        if hd > 0.1 then
            pcall(function() item.prompt:InputHoldBegin() end)
            task.wait(math.min(hd + 0.15, 3))
            pcall(function() item.prompt:InputHoldEnd() end)
            task.wait(0.15)
        end
    end

    -- 3) Fallback VIM E
    if item.prompt.Parent and item.prompt.Enabled and VIM and vim_ok then
        pcall(function()
            VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
            task.wait(0.08)
            VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
        end)
    end

    task.wait(0.25)

    -- Verify
    local afterBP = 0
    if bp then for _,c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then afterBP=afterBP+1 end end end
    local afterHand = 0
    if ch then for _,c in ipairs(ch:GetChildren()) do if c:IsA("Tool") then afterHand=afterHand+1 end end end
    local afterObj = item.obj and item.obj.Parent ~= nil

    local success = false
    local reason = ""
    if afterBP > beforeBP then success = true; reason = "backpack+"..(afterBP-beforeBP)
    elseif afterHand > beforeHand then success = true; reason = "hand+"..(afterHand-beforeHand)
    elseif beforeObj and not afterObj then success = true; reason = "object-removed"
    elseif not item.prompt.Parent then success = true; reason = "prompt-gone"
    elseif not item.prompt.Enabled then success = true; reason = "prompt-disabled"
    else reason = "no-change"
    end

    return success, reason
end

-- ═════════ АВТОБАЙ ЦИКЛ ═════════
local function startAutoBuy()
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    S.AutoBuy = true
    S.AutoThread = task.spawn(function()
        while S.AutoBuy do
            -- собрать выбранные
            local queue = {}
            for _,item in ipairs(S.Items) do
                if S.Selected[item.id] and item.prompt and item.prompt.Parent and item.prompt.Enabled then
                    table.insert(queue, item)
                end
            end

            if #queue == 0 then
                log("автобай: очередь пуста, ожидание", C.dim)
                task.wait(2)
                if not S.AutoBuyLoop then
                    S.AutoBuy = false
                    log("автобай завершён (loop=off)", C.gold)
                    break
                end
                // rescan
                scanAll()
                continue
            end

            for _,item in ipairs(queue) do
                if not S.AutoBuy then break end
                if not item.prompt.Parent or not item.prompt.Enabled then continue end

                S.TotalBuyAttempts = S.TotalBuyAttempts + 1
                S.LastBuyName = item.name

                local okB, why = buyOne(item, S.AutoBuyTP)
                if okB then
                    S.TotalBuySuccess = S.TotalBuySuccess + 1
                    S.LastBuyStatus = "✓ "..why
                    log(("✓ КУПЛЕНО: %s [%s] — %s"):format(item.name, item.shopName, why), C.green)
                    sound(SFX.ok)
                else
                    S.TotalBuyFail = S.TotalBuyFail + 1
                    S.LastBuyStatus = "✗ "..why
                    log(("✗ провал: %s [%s] — %s"):format(item.name, item.shopName, why), C.red)
                end

                task.wait(S.AutoBuyInterval)
            end

            if not S.AutoBuyLoop then
                S.AutoBuy = false
                log(("═══ АВТОБАЙ завершён: %d успех / %d провал ═══"):format(S.TotalBuySuccess, S.TotalBuyFail), C.accent)
                break
            end
            task.wait(1)
        end
        S.AutoBuy = false
        S.AutoThread = nil
    end)
end

local function stopAutoBuy()
    S.AutoBuy = false
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    log("⏹ автобай остановлен", C.gold)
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
    hum_moveto = function()
        local h=getHum(); local r=getRoot()
        if not h or not r then return false end
        local t=r.Position+Vector3.new(math.random(-3,3),0,math.random(-3,3))
        pcall(function() h:MoveTo(t) end)
        task.wait(0.2)
        local r2=getRoot()
        if r2 then pcall(function() h:MoveTo(r2.Position) end) end
        return true
    end,
    hum_jump = function()
        local h=getHum(); if not h then return false end
        local ok2 = pcall(function()
            h.Jump=true
            h:ChangeState(Enum.HumanoidStateType.Jumping)
        end)
        task.wait(0.1); return ok2
    end,
    hum_sit = function()
        local h=getHum(); if not h then return false end
        local ok2 = pcall(function() h.Sit=true; task.wait(0.15); h.Sit=false end)
        return ok2
    end,
    vu_capture = function()
        if not VU then return false end
        return pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new(0,0)) end)
    end,
    vu_keypress = function()
        if not VU then return false end
        local keys={Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D}
        local k=keys[math.random(1,#keys)]
        return pcall(function() VU:CaptureController(); VU:KeyPress(k) end)
    end,
    vim_hold = function()
        if not VIM or not vim_ok then return false end
        local keys={Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D}
        local k=keys[math.random(1,#keys)]
        local ok2=pcall(function() VIM:SendKeyEvent(true,k,false,game) end)
        task.wait(0.12)
        pcall(function() VIM:SendKeyEvent(false,k,false,game) end)
        return ok2
    end,
    speed_impulse = function()
        local h=getHum(); if not h then return false end
        local orig=h.WalkSpeed
        pcall(function() h.WalkSpeed=orig+0.5 end)
        task.wait(0.05)
        pcall(function() h.WalkSpeed=orig end)
        return true
    end,
    camera_rotate = function()
        local cam = WS.CurrentCamera; if not cam then return false end
        return pcall(function()
            local orig=cam.CFrame
            cam.CFrame = orig * CFrame.Angles(math.rad(math.random(-8,8)), math.rad(math.random(-25,25)), 0)
            task.wait(0.1)
            cam.CFrame = orig
        end)
    end,
}
local afkQueue = {"hum_move","vu_capture","hum_moveto","vu_keypress","vim_hold","hum_move","camera_rotate","hum_jump","vu_capture","hum_moveto","speed_impulse","hum_sit"}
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
            -- пропустить если автобай сейчас двигает
            if S.AutoBuy and S.AutoBuyTP then
                -- автобай сам по себе двигает, не нужно ещё
            else
                pcall(runAFKAction)
            end
        end
    end)
end

local function stopAntiAFK()
    S.AntiAFK = false
    if S.AFKThread then pcall(task.cancel, S.AFKThread); S.AFKThread = nil end
end

-- ═════════ ВСПОМОГАТЕЛЬНОЕ ═════════
local function rememberSpawn()
    local r = getRoot()
    if r then S.SpawnPos = r.Position; saveCfg(); return true end
    return false
end
local function autoSpawn()
    local ok2, sp = pcall(function() return WS:FindFirstChildOfClass("SpawnLocation") end)
    if ok2 and sp then S.SpawnPos = sp.Position; saveCfg(); return true end
    return false
end

-- ═════════ UI ═════════
local gui = Instance.new("ScreenGui")
gui.Name = "KaisarAutoBuy"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global; gui.Parent = PG; gui.IgnoreGuiInset = true

-- ═════════ СТАТУС-ПЛАШКА ═════════
local badge = mk("Frame", {
    Size = UDim2.new(0, 260, 0, 64), Position = UDim2.new(1, -272, 0, 12),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ZIndex = 50,
}, gui)
round(badge, 10); stroke(badge, C.cyan, 2, 0)
local badgeAccent = mk("Frame", { Size = UDim2.new(0,3,1,-16), Position = UDim2.new(0,6,0,8),
    BackgroundColor3 = C.cyan, BorderSizePixel = 0, ZIndex = 51 }, badge)
round(badgeAccent, 2)
local badgeDot = mk("Frame", { Size = UDim2.new(0,10,0,10), Position = UDim2.new(0,16,0,10),
    BackgroundColor3 = C.green, BorderSizePixel = 0, ZIndex = 52 }, badge)
round(badgeDot, 5)
local badgeTitle = mk("TextLabel", { Size = UDim2.new(1,-70,0,14), Position = UDim2.new(0,32,0,8),
    BackgroundTransparency = 1, Text = "Kaisar",
    TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, badge)
local badgeStatus = mk("TextLabel", { Size = UDim2.new(1,-20,0,12), Position = UDim2.new(0,12,0,26),
    BackgroundTransparency = 1, Text = "BUY:OFF · AFK:OFF",
    TextColor3 = C.dim, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, badge)
local badgeInfo = mk("TextLabel", { Size = UDim2.new(1,-20,0,12), Position = UDim2.new(0,12,0,40),
    BackgroundTransparency = 1, Text = "—",
    TextColor3 = C.cyan, Font = Enum.Font.Code, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, badge)
local badgeOpen = mk("TextButton", { Size = UDim2.new(0,20,0,20), Position = UDim2.new(1,-26,0,8),
    BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = "□",
    TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
    AutoButtonColor = false, Active = true, ZIndex = 52 }, badge)
round(badgeOpen, 4); stroke(badgeOpen, C.border, 1, 0.4)

-- ═════════ ГЛАВНОЕ ОКНО ═════════
local WIN_W, WIN_H = 520, 720
local win = mk("Frame", { Size = UDim2.new(0,WIN_W,0,WIN_H),
    Position = UDim2.new(0.5,-WIN_W/2,0.5,-WIN_H/2),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1 }, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)
mk("Frame", { Size = UDim2.new(1,24,1,24), Position = UDim2.new(0,-12,0,-12),
    BackgroundColor3 = C.accent, BackgroundTransparency = 0.92, BorderSizePixel = 0, ZIndex = 0 }, gui)
round(_G.lastGlow or win, 20)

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
local titleL = mk("TextLabel", { Size = UDim2.new(0,320,0,20), Position = UDim2.new(0,58,0,8),
    BackgroundTransparency = 1, Text = "AUTO BUY + ANTI-AFK",
    TextColor3 = C.text, Font = Enum.Font.GothamBlack, TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)
local tg = Instance.new("UIGradient")
tg.Color = ColorSequence.new({ColorSequenceKeypoint.new(0,C.text),ColorSequenceKeypoint.new(0.5,C.neon),ColorSequenceKeypoint.new(1,C.cyan)})
tg.Parent = titleL
local verBadge = mk("TextLabel", { Size = UDim2.new(0,40,0,14), Position = UDim2.new(0,118,0,12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v1",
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
local minBtn = mkHeaderBtn("−", -60, C.cyan, function()
    if win.Visible then win.Visible = false; badge.Visible = true
    else win.Visible = true; badge.Visible = false end
end)
mkHeaderBtn("✕", -30, C.red, function()
    saveCfg(); stopAutoBuy(); stopAntiAFK(); gui:Destroy()
end).BackgroundColor3 = C.red

-- drag
do
    local dragging, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true; ds = i.Position; sp = win.Position
        end
    end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
    UIS.InputChanged:Connect(function(i)
        if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y)
        end
    end)
end

-- ═════════ ТАБЫ ═════════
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

local TAB_COUNT = 4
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

local tabShops = addTab("shops", "Магазины", "🏪")
local tabAutoBuy = addTab("autobuy", "Автобай", "🛒")
local tabAFK = addTab("afk", "АнтиАФК", "💤")
local tabSettings = addTab("settings", "Настройки", "⚙")

-- ═════════ ОБЩИЕ UI БЛОКИ ═════════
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

local function badge(parent, text, color, order, height)
    local l = mk("TextLabel", { Size = UDim2.new(1,0,0,height or 24), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, Text = text, TextColor3 = color or C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(l, 7); stroke(l, color or C.cyan, 1, 0.5); pad(l, 4); return l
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
        local pct = math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1)
        local val = minv + (maxv-minv)*pct
        st.Value = val; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-6,0.5,-6)
        vlbl.Text = fmt(val); if fire ~= false then pcall(cb, val) end
    end
    local function setV(v, fire)
        v = math.clamp(v or def, minv, maxv)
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

-- ═════════ TAB: Магазины ═════════
local shopsOrd = 1
section(tabShops, "Сканер", "🔍", shopsOrd, C.neon); shopsOrd = shopsOrd + 1

local scanStatusBadge = badge(tabShops, "Не сканировано", C.dim, shopsOrd); shopsOrd = shopsOrd + 1

local btnScanRow = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundTransparency = 1, LayoutOrder = shopsOrd, ZIndex = 3 }, tabShops)
shopsOrd = shopsOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,4), VerticalAlignment = Enum.VerticalAlignment.Center }, btnScanRow)

local function mkRowBtn(parent, text, col, cb, width)
    local b = mk("TextButton", { Size = UDim2.new(width or 1/2, -2, 1, 0), BackgroundColor3 = col, BackgroundTransparency = 0.85,
        BorderSizePixel = 0, Text = text, TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, parent)
    round(b, 7); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() pcall(cb) end); return b
end

local function doScanUI()
    scanStatusBadge.Text = "🔍 Сканирую..."
    scanStatusBadge.TextColor3 = C.cyan
    task.spawn(function()
        local n = scanAll(function(i, total)
            if i % 2000 == 0 then
                scanStatusBadge.Text = ("🔍 %d / %d"):format(i, total)
            end
        end)
        local shopsCount = 0
        for _ in pairs(S.Shops) do shopsCount = shopsCount + 1 end
        scanStatusBadge.Text = ("✓ %d товаров в %d магазинах (%.1fs)"):format(n, shopsCount, S.ScanStats.time)
        scanStatusBadge.TextColor3 = C.green
        log(("скан: %d товаров / %d магазинов"):format(n, shopsCount), C.green)
        rebuildShopList()
    end)
end

mkRowBtn(btnScanRow, "🔍 Сканировать всё", C.accent, doScanUI, 0.5)
mkRowBtn(btnScanRow, "✓ Выбрать всё", C.green, function()
    for _,item in ipairs(S.Items) do S.Selected[item.id] = true end
    saveCfg(); rebuildShopList()
end, 0.25)
mkRowBtn(btnScanRow, "✗ Снять", C.red, function()
    S.Selected = {}
    saveCfg(); rebuildShopList()
end, 0.25)

section(tabShops, "Магазины и товары", "🏪", shopsOrd, C.gold); shopsOrd = shopsOrd + 1

local shopsScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,380), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = shopsOrd, ZIndex = 3 }, tabShops)
round(shopsScroll, 8); stroke(shopsScroll, C.border, 1, 0.5); pad(shopsScroll, 5)
pcall(function() shopsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0,6) }, shopsScroll)
shopsOrd = shopsOrd + 1

local function rebuildShopList()
    for _,c in ipairs(shopsScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end

    if not next(S.Shops) then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, shopsScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = "Пусто — нажми Сканировать",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
        return
    end

    -- сортировка магазинов по имени
    local shopList = {}
    for _,s in pairs(S.Shops) do table.insert(shopList, s) end
    table.sort(shopList, function(a,b) return a.name:lower() < b.name:lower() end)

    for _,shop in ipairs(shopList) do
        local isExp = S.Expanded[shop.key] ~= false  -- по умолчанию раскрыто
        S.Expanded[shop.key] = isExp

        -- Card
        local card = mk("Frame", { Size = UDim2.new(1,0,0, isExp and 40 + #shop.items*30 + 8 or 40),
            BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 4 }, shopsScroll)
        round(card, 8); stroke(card, isExp and C.accent or C.border, 1, isExp and 0.3 or 0.5)

        -- Header магазина
        local shopSelected = 0
        for _,it in ipairs(shop.items) do if S.Selected[it.id] then shopSelected = shopSelected + 1 end end

        local headerBtn = mk("TextButton", { Size = UDim2.new(1,0,0,40), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, Text = "", AutoButtonColor = false, Active = true, ZIndex = 5 }, card)
        round(headerBtn, 8)

        local arrow = mk("TextLabel", { Size = UDim2.new(0,20,0,40), Position = UDim2.new(0,4,0,0),
            BackgroundTransparency = 1, Text = isExp and "▾" or "▸",
            TextColor3 = C.accent, Font = Enum.Font.GothamBlack, TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, card)
        local shopIcon = mk("Frame", { Size = UDim2.new(0,26,0,26), Position = UDim2.new(0,30,0,7),
            BackgroundColor3 = C.accent, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 6 }, card)
        round(shopIcon, 6)
        mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "🏪",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, shopIcon)
        mk("TextLabel", { Size = UDim2.new(1,-180,0,16), Position = UDim2.new(0,66,0,6),
            BackgroundTransparency = 1, Text = shop.name, TextColor3 = C.text,
            Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, card)
        mk("TextLabel", { Size = UDim2.new(1,-180,0,12), Position = UDim2.new(0,66,0,22),
            BackgroundTransparency = 1, Text = ("%d товаров · %d выбрано"):format(#shop.items, shopSelected),
            TextColor3 = shopSelected > 0 and C.green or C.dim,
            Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, card)

        -- Select all in shop
        local selAllBtn = mk("TextButton", { Size = UDim2.new(0,54,0,22), Position = UDim2.new(1,-60,0,9),
            BackgroundColor3 = C.green, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "✓ Всё",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
            AutoButtonColor = false, Active = true, ZIndex = 7 }, card)
        round(selAllBtn, 5); stroke(selAllBtn, C.green, 1, 0.3)
        selAllBtn.MouseButton1Click:Connect(function()
            pcall(function()
                local allSel = true
                for _,it in ipairs(shop.items) do
                    if not S.Selected[it.id] then allSel = false; break end
                end
                for _,it in ipairs(shop.items) do
                    S.Selected[it.id] = not allSel or nil
                end
                saveCfg(); rebuildShopList()
            end)
        end)

        -- Toggle expand
        headerBtn.MouseButton1Click:Connect(function()
            S.Expanded[shop.key] = not S.Expanded[shop.key]
            rebuildShopList()
        end)

        if isExp then
            local y = 44
            for _,it in ipairs(shop.items) do
                local row = mk("Frame", { Size = UDim2.new(1,-8,0,28), Position = UDim2.new(0,4,0,y),
                    BackgroundColor3 = S.Selected[it.id] and Color3.fromRGB(30,60,40) or C.bgDeep,
                    BorderSizePixel = 0, ZIndex = 5 }, card)
                round(row, 5)
                local rowStroke = stroke(row, S.Selected[it.id] and C.green or C.border, 1, 0.5)

                local cb = mk("Frame", { Size = UDim2.new(0,18,0,18), Position = UDim2.new(0,6,0.5,-9),
                    BackgroundColor3 = S.Selected[it.id] and C.green or C.bg, BorderSizePixel = 0, ZIndex = 6 }, row)
                round(cb, 4); stroke(cb, S.Selected[it.id] and C.green or C.border2, 1, 0.3)
                if S.Selected[it.id] then
                    mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "✓",
                        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, cb)
                end

                mk("TextLabel", { Size = UDim2.new(1,-190,0,14), Position = UDim2.new(0,30,0,2),
                    BackgroundTransparency = 1, Text = it.name, TextColor3 = S.Selected[it.id] and C.green or C.text2,
                    Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, row)
                local subTxt = it.action ~= "" and it.action or it.parentName
                if it.price then subTxt = subTxt.." · $"..tostring(it.price) end
                mk("TextLabel", { Size = UDim2.new(1,-190,0,10), Position = UDim2.new(0,30,0,14),
                    BackgroundTransparency = 1, Text = subTxt, TextColor3 = C.cyan,
                    Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 }, row)

                mk("TextLabel", { Size = UDim2.new(0,52,1,0), Position = UDim2.new(1,-84,0,0),
                    BackgroundTransparency = 1, Text = fmtDist(it.dist),
                    TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
                    TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 }, row)

                -- 📡 TP к товару
                local tpBtn = mk("TextButton", { Size = UDim2.new(0,28,0,20), Position = UDim2.new(1,-32,0.5,-10),
                    BackgroundColor3 = C.cyan, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "📡",
                    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 11,
                    AutoButtonColor = false, Active = true, ZIndex = 7 }, row)
                round(tpBtn, 4); stroke(tpBtn, C.cyan, 1, 0.3)
                tpBtn.MouseButton1Click:Connect(function()
                    pcall(function()
                        if it.pos then tpTo(it.pos + Vector3.new(0,2,0)); sound(SFX.tp) end
                    end)
                end)

                -- Click для checkbox
                local clickArea = mk("TextButton", { Size = UDim2.new(1,-85,1,0), Position = UDim2.new(0,0,0,0),
                    BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 5 }, row)
                clickArea.MouseButton1Click:Connect(function()
                    pcall(function()
                        S.Selected[it.id] = (not S.Selected[it.id]) or nil
                        saveCfg()
                        cb.BackgroundColor3 = S.Selected[it.id] and C.green or C.bg
                        row.BackgroundColor3 = S.Selected[it.id] and Color3.fromRGB(30,60,40) or C.bgDeep
                        rowStroke.Color = S.Selected[it.id] and C.green or C.border
                        local lbl = cb:FindFirstChildWhichIsA("TextLabel")
                        if S.Selected[it.id] and not lbl then
                            mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "✓",
                                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 12,
                                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 }, cb)
                        elseif not S.Selected[it.id] and lbl then lbl:Destroy() end
                    end)
                end)

                y = y + 30
            end
        end
    end
end

-- ═════════ TAB: Автобай ═════════
local abOrd = 1
section(tabAutoBuy, "Автобай", "🛒", abOrd, C.green); abOrd = abOrd + 1

local abStatusBadge = badge(tabAutoBuy, "OFF · ждёт запуска", C.dim, abOrd); abOrd = abOrd + 1

local abStatBadge = badge(tabAutoBuy, "Куплено: 0 · Провал: 0 · Попыток: 0", C.text2, abOrd, 22); abOrd = abOrd + 1

local abLastBadge = badge(tabAutoBuy, "—", C.dim, abOrd, 22); abOrd = abOrd + 1

local abBtnRow = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundTransparency = 1, LayoutOrder = abOrd, ZIndex = 3 }, tabAutoBuy)
abOrd = abOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,5), VerticalAlignment = Enum.VerticalAlignment.Center }, abBtnRow)

mkRowBtn(abBtnRow, "▶ СТАРТ АВТОБАЙ", C.green, function()
    if not next(S.Selected) then
        notify("Ничего не выбрано — иди в Магазины", C.gold); return
    end
    if not S.SpawnPos then
        if not autoSpawn() then
            notify("Спавн не задан — жми 📍", C.gold); return
        end
    end
    startAutoBuy()
    abStatusBadge.Text = "🟢 ON · работает"
    abStatusBadge.TextColor3 = C.green
    local s = abStatusBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.green end
end, 0.5)

mkRowBtn(abBtnRow, "⏹ СТОП", C.red, function()
    stopAutoBuy()
    abStatusBadge.Text = "⏸ OFF · остановлен"
    abStatusBadge.TextColor3 = C.dim
    local s = abStatusBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.dim end
end, 0.5)

section(tabAutoBuy, "Настройки покупки", "⚙", abOrd, C.cyan); abOrd = abOrd + 1

slider(tabAutoBuy, "Пауза между покупками (с)", 0.1, 5, S.AutoBuyInterval, function(v)
    S.AutoBuyInterval = v; saveCfg()
end, abOrd, 1); abOrd = abOrd + 1

toggle(tabAutoBuy, "Цикличный автобай", S.AutoBuyLoop, function(on)
    S.AutoBuyLoop = on; saveCfg()
end, abOrd); abOrd = abOrd + 1

toggle(tabAutoBuy, "TP перед покупкой", S.AutoBuyTP, function(on)
    S.AutoBuyTP = on; saveCfg()
end, abOrd); abOrd = abOrd + 1

button(tabAutoBuy, "🧹 Сбросить статистику", C.red, function()
    S.TotalBuyAttempts = 0; S.TotalBuySuccess = 0; S.TotalBuyFail = 0
    S.LastBuyName = "—"; S.LastBuyStatus = "—"
    abStatBadge.Text = "Куплено: 0 · Провал: 0 · Попыток: 0"
    abLastBadge.Text = "—"
    notify("статистика сброшена", C.red)
end, abOrd); abOrd = abOrd + 1

section(tabAutoBuy, "Спавн", "🏠", abOrd, C.accent); abOrd = abOrd + 1

local spawnBadge = badge(tabAutoBuy, "📍 не задан", C.dim, abOrd, 22); abOrd = abOrd + 1
local function updateSpawnBadge()
    if S.SpawnPos then
        spawnBadge.Text = ("📍 %.0f, %.0f, %.0f"):format(S.SpawnPos.X, S.SpawnPos.Y, S.SpawnPos.Z)
        spawnBadge.TextColor3 = C.green
        local s = spawnBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.green end
    else
        spawnBadge.Text = "📍 не задан — нажми Запомнить"
        spawnBadge.TextColor3 = C.dim
    end
end
updateSpawnBadge()

local spawnRow = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundTransparency = 1, LayoutOrder = abOrd, ZIndex = 3 }, tabAutoBuy)
abOrd = abOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,4), VerticalAlignment = Enum.VerticalAlignment.Center }, spawnRow)
mkRowBtn(spawnRow, "📍 Запомнить", C.accent2, function()
    if rememberSpawn() then updateSpawnBadge(); notify("спавн сохранён", C.green) end
end, 1/3)
mkRowBtn(spawnRow, "🎯 Найти", C.accent, function()
    if autoSpawn() then updateSpawnBadge(); notify("SpawnLocation найден", C.green) end
end, 1/3)
mkRowBtn(spawnRow, "↩ На спавн", C.cyan, function()
    if not S.SpawnPos then autoSpawn() end
    if S.SpawnPos then
        local r = getRoot()
        if r then
            pcall(function()
                LP.Character:PivotTo(CFrame.new(S.SpawnPos + Vector3.new(0,3,0)))
            end)
            notify("TP на спавн", C.cyan)
        end
    end
end, 1/3)

section(tabAutoBuy, "Лог покупок", "📜", abOrd, C.gold); abOrd = abOrd + 1
logLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,150), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "Жду...", TextColor3 = C.text, Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, RichText = true, LayoutOrder = abOrd, ZIndex = 3 }, tabAutoBuy)
round(logLbl, 8); stroke(logLbl, C.border, 1, 0.5); pad(logLbl, 6)
abOrd = abOrd + 1

-- ═════════ TAB: АнтиАФК ═════════
local afkOrd = 1
section(tabAFK, "АнтиАФК", "💤", afkOrd, C.green); afkOrd = afkOrd + 1

local afkStatusBadge = badge(tabAFK, "OFF", C.dim, afkOrd); afkOrd = afkOrd + 1

local afkDiagBadge = badge(tabAFK, "", C.dim, afkOrd, 22); afkOrd = afkOrd + 1
do
    afkDiagBadge.Text = ("VU: %s · VIM: %s"):format(vu_ok and "✓" or "✗", vim_ok and "✓" or "✗")
    afkDiagBadge.TextColor3 = (vu_ok or vim_ok) and C.cyan or C.orange
end

local afkStatsBadge = badge(tabAFK, "Действий: 0 · —", C.text2, afkOrd, 22); afkOrd = afkOrd + 1

local afkBtnRow = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundTransparency = 1, LayoutOrder = afkOrd, ZIndex = 3 }, tabAFK)
afkOrd = afkOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0,5), VerticalAlignment = Enum.VerticalAlignment.Center }, afkBtnRow)

mkRowBtn(afkBtnRow, "▶ Старт", C.green, function()
    startAntiAFK()
    afkStatusBadge.Text = "🟢 ON"
    afkStatusBadge.TextColor3 = C.green
    local s = afkStatusBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.green end
    notify("анти-афк включён", C.green)
end, 0.33)

mkRowBtn(afkBtnRow, "⏸ Стоп", C.red, function()
    stopAntiAFK()
    afkStatusBadge.Text = "OFF"
    afkStatusBadge.TextColor3 = C.dim
    local s = afkStatusBadge:FindFirstChildOfClass("UIStroke"); if s then s.Color = C.dim end
    notify("анти-афк выключен", C.gold)
end, 0.33)

mkRowBtn(afkBtnRow, "⚡ Триггер", C.cyan, function()
    runAFKAction()
    notify("выполнено действие", C.cyan)
end, 0.33)

section(tabAFK, "Настройки", "⚙", afkOrd, C.cyan); afkOrd = afkOrd + 1
slider(tabAFK, "Интервал (сек)", 3, 60, S.AntiAFKMicro, function(v)
    S.AntiAFKMicro = math.floor(v); saveCfg()
end, afkOrd); afkOrd = afkOrd + 1

-- ═════════ TAB: Настройки ═════════
local setOrd = 1
section(tabSettings, "Сканер", "🔍", setOrd, C.neon); setOrd = setOrd + 1

slider(tabSettings, "Радиус скана (студ)", 5000, 1e9, S.ScanRange, function(v)
    S.ScanRange = math.floor(v); saveCfg()
end, setOrd); setOrd = setOrd + 1

section(tabSettings, "Отладка", "🐛", setOrd, C.orange); setOrd = setOrd + 1
toggle(tabSettings, "Логи в консоль", S.Verbose, function(on) S.Verbose = on; saveCfg() end, setOrd); setOrd = setOrd + 1

section(tabSettings, "Инфо", "ℹ", setOrd, C.dim); setOrd = setOrd + 1
local execName = "?"
do
    local ok2, n = pcall(function() return identifyexecutor and identifyexecutor() or "?" end)
    if ok2 then execName = tostring(n) end
end
badge(tabSettings, ("Executor: "..execName):sub(1, 46), C.dim, setOrd, 22); setOrd = setOrd + 1
badge(tabSettings, ("API: FP=%s FD=%s FT=%s"):format(
    API.fireproximityprompt and "✓" or "✗",
    API.fireclickdetector and "✓" or "✗",
    API.firetouchinterest and "✓" or "✗"
), C.dim, setOrd, 22); setOrd = setOrd + 1

button(tabSettings, "🗑 Очистить сохранение", C.red, function()
    pcall(function() if delfile then delfile("kaisar_autobuy.json") end end)
    S.Selected = {}
    notify("сохранение очищено", C.red)
end, setOrd); setOrd = setOrd + 1

-- ═════════ ПЕРЕТАСКИВАНИЕ БЕЙДЖА ═════════
do
    local dragging, ds, sp = false, nil, nil
    badge.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true; ds = i.Position; sp = badge.Position
        end
    end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
    UIS.InputChanged:Connect(function(i)
        if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            badge.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y)
        end
    end)
end

badgeOpen.MouseButton1Click:Connect(function()
    win.Visible = true; badge.Visible = false
end)

-- Начальное состояние — окно показано, бейдж скрыт
badge.Visible = false

-- ═════════ ОБНОВЛЕНИЕ СТАТУСОВ ═════════
task.spawn(function()
    while gui and gui.Parent do
        task.wait(0.2)
        pcall(function()
            -- badge
            local abOn = S.AutoBuy
            local afkOn = S.AntiAFK
            badgeStatus.Text = ("BUY:%s · AFK:%s"):format(abOn and "ON" or "OFF", afkOn and "ON" or "OFF")
            badgeStatus.TextColor3 = (abOn or afkOn) and C.green or C.dim
            badgeDot.BackgroundColor3 = (abOn or afkOn) and C.green or C.red
            badgeTitle.TextColor3 = (abOn or afkOn) and C.text or C.dim
            if abOn then
                badgeInfo.Text = ("🛒 %d ✓ / %d ✗ · %s"):format(S.TotalBuySuccess, S.TotalBuyFail, S.LastBuyName)
            elseif afkOn then
                badgeInfo.Text = ("💤 %d действ · %s"):format(S.AFKStats.actions, S.AFKStats.lastAction)
            else
                badgeInfo.Text = "—"
            end

            -- autobuy status
            if abOn then
                abStatusBadge.Text = ("🟢 ON · очередь: попыток %d"):format(S.TotalBuyAttempts)
                abStatusBadge.TextColor3 = C.green
            else
                abStatusBadge.Text = "⏸ OFF"
                abStatusBadge.TextColor3 = C.dim
            end
            abStatBadge.Text = ("Куплено: %d · Провал: %d · Попыток: %d"):format(S.TotalBuySuccess, S.TotalBuyFail, S.TotalBuyAttempts)
            abLastBadge.Text = S.LastBuyName ~= "—" and ("%s [%s]"):format(S.LastBuyName, S.LastBuyStatus) or "—"

            -- afk
            if afkOn then
                afkStatusBadge.Text = "🟢 ON · "..S.AFKStats.lastAction
                afkStatusBadge.TextColor3 = C.green
            else
                afkStatusBadge.Text = "OFF"
                afkStatusBadge.TextColor3 = C.dim
            end
            afkStatsBadge.Text = ("Действий: %d · %s"):format(S.AFKStats.actions, S.AFKStats.lastAction)
        end)
    end
end)

-- ═════════ СТАРТ ═════════
switchTab("shops")

task.spawn(function()
    task.wait(0.3)
    -- автоспавн
    if not S.SpawnPos then
        if autoSpawn() then
            updateSpawnBadge()
            log(("спавн: %.0f,%.0f,%.0f"):format(S.SpawnPos.X, S.SpawnPos.Y, S.SpawnPos.Z), C.green)
        else
            log("SpawnLocation не найден — жми 📍", C.gold)
        end
    else
        updateSpawnBadge()
    end

    -- авто-скан
    log("начинаю скан workspace...", C.cyan)
    local n = scanAll(function(i, total)
        if i % 2000 == 0 and scanStatusBadge then
            scanStatusBadge.Text = ("🔍 %d / %d"):format(i, total)
        end
    end)
    local shopsCount = 0
    for _ in pairs(S.Shops) do shopsCount = shopsCount + 1 end
    scanStatusBadge.Text = ("✓ %d товаров в %d магазинах"):format(n, shopsCount)
    scanStatusBadge.TextColor3 = C.green
    log(("скан: %d товаров / %d магазинов (%.1fs)"):format(n, shopsCount, S.ScanStats.time), C.green)
    rebuildShopList()

    if S.AntiAFK then
        startAntiAFK()
        log("анти-афк автозапуск", C.green)
    end
end)

notify("Kaisar AutoBuy готов · сканирую workspace...", C.green)

end)

if ok then print("[Kaisar AutoBuy+AntiAFK] ✓ OK")
else warn("[Kaisar AutoBuy+AntiAFK] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
