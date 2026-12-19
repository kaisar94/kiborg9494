-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Lite v54.5 — Cheats tab (damage/attack-speed/money/cooldown) + ThrowBoost + all v54.3
-- NEW: Cheats — DamageMult, AttackSpeed, MoneyMult, NoCooldown, AutoFire, InstantKill
-- NEW: hookmetamethod __namecall — TakeDamage/Activated/FireServer intercept
-- NEW: ThrowBoost — auto-boost Tools leaving character + velocity parts
-- KEPT: all v54.3 features (HiddenMonitor, Throw, smart scanner, UI polish)

-- ═══════════ RE-INJECT GUARD ═══════════
if _G.__KAISAR_V545 then
    local prev = _G.__KAISAR_V545
    for _, c in pairs(prev._conns or {}) do pcall(function() c:Disconnect() end) end
    if prev._gui then pcall(function() prev._gui:Destroy() end) end
    if prev._afkThread then pcall(function() task.cancel(prev._afkThread) end) end
    if prev._watchConn then pcall(function() prev._watchConn:Disconnect() end) end
    if prev._monThread then pcall(function() task.cancel(prev._monThread) end) end
    if prev._monConns then for _, c in pairs(prev._monConns) do pcall(function() c:Disconnect() end) end end
    if prev._boostConns then for _, c in pairs(prev._boostConns) do pcall(function() c:Disconnect() end) end end
    if prev._cheatThreads then for _, t in pairs(prev._cheatThreads) do pcall(function() task.cancel(t) end) end end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local CS = game:GetService("CollectionService")
local WS = workspace
local LP = Players.LocalPlayer

local function _d(s, k)
    k = k or 0x5A
    local t = {}
    for i = 1, #s do t[i] = string.char(bit32.bxor(string.byte(s, i), k)) end
    return table.concat(t)
end
local GUI_NAME = _d("\17\59\51\41\59\40\22\51\46\63")
local PRINT_PREFIX = _d("\17\59\51\41\59\40")
local BV_NAME = _d("\28\54\35\24\53\62\35\12\63\54\53\57\51\46\35")
local BG_NAME = "FlyBodyGyro"

local function jitter(base, pct)
    pct = pct or 0.35
    return base * (1 + (math.random() - 0.5) * 2 * pct)
end
local function spcall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then pcall(function() print(PRINT_PREFIX .. " ERR: " .. tostring(err)) end) end
    return ok, err
end

local ok, err = pcall(function()

-- ═══════════ STATE ═══════════
local S = {
    Speed={on=false, val=100}, Jump={on=false, val=300},
    God=false, AFK=true, afkThread=nil,
    Fly={on=false, speed=50},
    Noclip={on=false}, Invisible={on=false}, Fullbright={on=false, saved=nil},
    ESPPlayers={on=false, highlights={}},
    ItemESP={on=false, highlights={}, billboards={}},
    Freecam={on=false, savedType=nil, savedCF=nil, pos=nil, rot=nil},
    AntiVoid={on=false}, ClickTP={on=false}, Spectate={on=false, target=nil},
    AntiRagdoll={on=false}, CharScale={on=false, val=1},
    DeepScan=false, LoS={on=true},
    Filters={MaxSize=0, MaxTransparency=1, OnlyAnchored=false},

    Throw = { power=50, upBias=30, auto=false, lastTool=nil, cooldown=0.2, lastThrowAt=0 },

    -- NEW: Cheats
    Cheats = {
        DamageMult = {on=false, val=5},
        AttackSpeed = {on=false, val=3},
        MoneyMult = {on=false, val=10},
        NoCooldown = {on=false},
        AutoFire = {on=false, interval=0.1},
        InstantKill = {on=false},
        ThrowBoost = {on=false, mult=3, minSpeed=5, maxSpeed=500, count=0},
        MoneyStatName = "Money",
        moneyThread = nil,
        autoFireThread = nil,
        hookInstalled = false,
        hookMethod = "none",
    },

    HiddenMonitor = {
        on=false, interval=5, thread=nil, filter="pickable",
        events={}, scans=0, added=0, removed=0, lastRun=0,
        connAdded=nil, connRemoving=nil,
    },

    SpawnPos=nil,
    Items={}, ItemsPrev={}, NewKeys={}, GoneCount=0,
    ScanRange=5e8,
    ListQuery="", ListFilter="all", ListSort="priority", ListLocation="all",
    Total=0, SessionTaken=0, TPCount=0,
    Progress={},
    SuccessByKind={}, FailCount={}, DeadKeys={},
    Hotspot={location="", count=0},
    Det={MinTPInterval=0.05, lastTP=0, PromptCooldown=0.05, lastPrompt=0},
    ScanStats={objects=0, found=0, time=0,
        tpBackCount=0, lastScanProgress=0, lastScanTotal=0, lastScanFound=0,
        byKind={fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0}, locations=0},
    Prof={scanMs=0, tpMs=0, grabMs=0, lastScanAt=0},
    _conns={},
    _lastEventText="",
    Minimized=false, CompactUI=false, ActiveTab="farm",
    WinX=0, WinY=0, WinXSaved=false, WinYSaved=false,
    Debug=true,
}

_G.__KAISAR_V545 = {
    _conns = S._conns, _gui = nil, _afkThread = nil,
    _watchConn = nil, _monThread = nil, _monConns = nil,
    _boostConns = nil, _cheatThreads = {},
}

local function track(name, conn)
    if S._conns[name] then pcall(function() S._conns[name]:Disconnect() end) end
    S._conns[name] = conn
    return conn
end
local function untrack(name)
    if S._conns[name] then pcall(function() S._conns[name]:Disconnect() end); S._conns[name] = nil end
end
local function disconnectAll(prefix)
    for k, c in pairs(S._conns) do
        if not prefix or k:sub(1, #prefix) == prefix then
            pcall(function() c:Disconnect() end); S._conns[k] = nil
        end
    end
end

local function getPG() return LP:FindFirstChildOfClass("PlayerGui") end
local PlayerGui = getPG()
if not PlayerGui then
    local t0 = tick()
    repeat task.wait(0.1); PlayerGui = getPG() until PlayerGui or tick() - t0 > 10
end
if not PlayerGui then warn(PRINT_PREFIX..": no PlayerGui"); return end
for _, o in ipairs(PlayerGui:GetChildren()) do
    if o:IsA("ScreenGui") and o.Name == GUI_NAME then pcall(function() o:Destroy() end) end
end

-- ═══════════ API DETECT ═══════════
local API = {
    fireclickdetector = type(fireclickdetector) == "function",
    firetouchinterest = type(firetouchinterest) == "function",
    fireproximityprompt = type(fireproximityprompt) == "function",
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
    identifyexecutor = type(identifyexecutor) == "function",
    hookmetamethod = type(hookmetamethod) == "function",
    getnamecallmethod = type(getnamecallmethod) == "function",
    newcclosure = type(newcclosure) == "function",
    requestStream = false,
}
pcall(function()
    API.requestStream = type(LP.RequestStreamAroundAsync) == "function"
end)
local function executorName()
    if API.identifyexecutor then
        local ok2, n = pcall(identifyexecutor)
        return ok2 and tostring(n) or "unknown"
    end
    return "unknown"
end

-- ═══════════ COLORS ═══════════
local C = {
    bg=Color3.fromRGB(10,10,14), bgDeep=Color3.fromRGB(6,6,10), card=Color3.fromRGB(20,20,28),
    card2=Color3.fromRGB(28,28,40), card3=Color3.fromRGB(36,36,50), hover=Color3.fromRGB(46,46,66),
    accent=Color3.fromRGB(168,85,247), accent2=Color3.fromRGB(99,102,241), neon=Color3.fromRGB(217,70,239),
    cyan=Color3.fromRGB(34,211,238), green=Color3.fromRGB(34,197,94), red=Color3.fromRGB(239,68,68),
    gold=Color3.fromRGB(250,204,21), orange=Color3.fromRGB(251,146,60),
    purple=Color3.fromRGB(147,51,234),
    text=Color3.fromRGB(240,240,248), text2=Color3.fromRGB(180,180,200),
    dim=Color3.fromRGB(120,120,140), border=Color3.fromRGB(48,48,68), border2=Color3.fromRGB(64,64,92),
}

-- ═══════════ UI HELPERS ═══════════
local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = parent; return o
end
local function round(o, r)
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c
end
local function stroke(o, col, th, tr)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1
    s.Transparency = tr or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
end
local function pad(o, p)
    local pd = Instance.new("UIPadding")
    pd.PaddingLeft = UDim.new(0, p); pd.PaddingRight = UDim.new(0, p)
    pd.PaddingTop = UDim.new(0, p); pd.PaddingBottom = UDim.new(0, p); pd.Parent = o
end
local function padL(o, p)
    local pd = Instance.new("UIPadding"); pd.PaddingLeft = UDim.new(0, p); pd.Parent = o
end
local function grad(o, c1, c2, rot)
    local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(c1, c2); g.Rotation = rot or 90; g.Parent = o; return g
end
local function gradTri(o, c1, c2, c3, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new({ColorSequenceKeypoint.new(0,c1), ColorSequenceKeypoint.new(0.5,c2), ColorSequenceKeypoint.new(1,c3)})
    g.Rotation = rot or 90; g.Parent = o; return g
end
local function tween(o, ti, props) local t = TweenSvc:Create(o, ti, props); t:Play(); return t end
local function fmtDist(d)
    if d >= 1000 then return ("%.1fkm"):format(d/1000) end
    return ("%.0fm"):format(d)
end

-- ═══════════ CHAR HELPERS ═══════════
local function getHum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getBP() return LP:FindFirstChildOfClass("Backpack") end
local function isAlive() local h = getHum(); return h and h.Health > 0 end
local function objPos(o)
    local ok2, p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        return pp and pp.Position
    end)
    return ok2 and p or nil
end

local function sound(id)
    pcall(function()
        local s = Instance.new("Sound"); s.SoundId = "rbxassetid://"..id
        s.Volume = 0.22; s.Parent = SoundSvc; s:Play()
        task.delay(4, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967, fail=4612375236, tp=6895079853, spawn=9118823103, throw=4612375236 }

local function customLower(s)
    if type(s) ~= "string" then return "" end
    local r = string.lower(s)
    r = r:gsub("А","а"):gsub("Б","б"):gsub("В","в"):gsub("Г","г"):gsub("Д","д")
    r = r:gsub("Е","е"):gsub("Ё","ё"):gsub("Ж","ж"):gsub("З","з"):gsub("И","и")
    r = r:gsub("Й","й"):gsub("К","к"):gsub("Л","л"):gsub("М","м"):gsub("Н","н")
    r = r:gsub("О","о"):gsub("П","п"):gsub("Р","р"):gsub("С","с"):gsub("Т","т")
    r = r:gsub("У","у"):gsub("Ф","ф"):gsub("Х","х"):gsub("Ц","ц"):gsub("Ч","ч")
    r = r:gsub("Ш","ш"):gsub("Щ","щ"):gsub("Ъ","ъ"):gsub("Ы","ы"):gsub("Ь","ь")
    r = r:gsub("Э","э"):gsub("Ю","ю"):gsub("Я","я")
    return r
end

-- ═══════════ CONFIG ═══════════
local CFG = "kaisar_v545.json"
local PROG = "kaisar_v545_progress.json"
local function sw(p, d) if API.writefile then pcall(function() writefile(p, d) end) end end
local function sr(p)
    if not API.readfile then return nil end
    local ok2, d; pcall(function() d = readfile(p) end)
    return d
end
local function cfgSer()
    return HttpSvc:JSONEncode({
        Speed={on=S.Speed.on, val=S.Speed.val}, Jump={on=S.Jump.on, val=S.Jump.val},
        God=S.God, AFK=S.AFK, Fly={on=S.Fly.on, speed=S.Fly.speed},
        ScanRange=S.ScanRange, DeepScan=S.DeepScan, ItemESP=S.ItemESP.on, LoS=S.LoS,
        Throw={power=S.Throw.power, upBias=S.Throw.upBias, auto=S.Throw.auto},
        Cheats={
            DamageMult={on=S.Cheats.DamageMult.on, val=S.Cheats.DamageMult.val},
            AttackSpeed={on=S.Cheats.AttackSpeed.on, val=S.Cheats.AttackSpeed.val},
            MoneyMult={on=S.Cheats.MoneyMult.on, val=S.Cheats.MoneyMult.val},
            NoCooldown=S.Cheats.NoCooldown.on, AutoFire={on=S.Cheats.AutoFire.on, interval=S.Cheats.AutoFire.interval},
            InstantKill=S.Cheats.InstantKill.on,
            ThrowBoost={on=S.Cheats.ThrowBoost.on, mult=S.Cheats.ThrowBoost.mult, minSpeed=S.Cheats.ThrowBoost.minSpeed, maxSpeed=S.Cheats.ThrowBoost.maxSpeed},
            MoneyStatName=S.Cheats.MoneyStatName,
        },
        HiddenMonitor={on=S.HiddenMonitor.on, interval=S.HiddenMonitor.interval, filter=S.HiddenMonitor.filter},
        SpawnPos=S.SpawnPos and {X=S.SpawnPos.X, Y=S.SpawnPos.Y, Z=S.SpawnPos.Z} or nil,
        Debug=S.Debug, ListFilter=S.ListFilter, ListSort=S.ListSort,
    })
end
local function cfgApply(c)
    if type(c) ~= "table" then return end
    if type(c.Speed)=="table" then S.Speed.on=c.Speed.on==true; S.Speed.val=tonumber(c.Speed.val) or S.Speed.val end
    if type(c.Jump)=="table" then S.Jump.on=c.Jump.on==true; S.Jump.val=tonumber(c.Jump.val) or S.Jump.val end
    if type(c.Fly)=="table" then S.Fly.on=c.Fly.on==true; S.Fly.speed=tonumber(c.Fly.speed) or S.Fly.speed end
    S.God = c.God == true; S.AFK = c.AFK ~= false; S.Debug = c.Debug ~= false
    S.DeepScan = c.DeepScan == true; S.ItemESP.on = c.ItemESP == true; S.LoS = c.LoS ~= false
    if type(c.Throw) == "table" then
        S.Throw.power = tonumber(c.Throw.power) or 50
        S.Throw.upBias = tonumber(c.Throw.upBias) or 30
        S.Throw.auto = c.Throw.auto == true
    end
    if type(c.Cheats) == "table" then
        local ch = c.Cheats
        if type(ch.DamageMult)=="table" then S.Cheats.DamageMult.on=ch.DamageMult.on==true; S.Cheats.DamageMult.val=tonumber(ch.DamageMult.val) or 5 end
        if type(ch.AttackSpeed)=="table" then S.Cheats.AttackSpeed.on=ch.AttackSpeed.on==true; S.Cheats.AttackSpeed.val=tonumber(ch.AttackSpeed.val) or 3 end
        if type(ch.MoneyMult)=="table" then S.Cheats.MoneyMult.on=ch.MoneyMult.on==true; S.Cheats.MoneyMult.val=tonumber(ch.MoneyMult.val) or 10 end
        if type(ch.AutoFire)=="table" then S.Cheats.AutoFire.on=ch.AutoFire.on==true; S.Cheats.AutoFire.interval=tonumber(ch.AutoFire.interval) or 0.1 end
        if type(ch.ThrowBoost)=="table" then
            S.Cheats.ThrowBoost.on = ch.ThrowBoost.on==true
            S.Cheats.ThrowBoost.mult = tonumber(ch.ThrowBoost.mult) or 3
            S.Cheats.ThrowBoost.minSpeed = tonumber(ch.ThrowBoost.minSpeed) or 5
            S.Cheats.ThrowBoost.maxSpeed = tonumber(ch.ThrowBoost.maxSpeed) or 500
        end
        S.Cheats.NoCooldown.on = ch.NoCooldown == true
        S.Cheats.InstantKill = ch.InstantKill == true
        if ch.MoneyStatName then S.Cheats.MoneyStatName = ch.MoneyStatName end
    end
    if type(c.HiddenMonitor) == "table" then
        S.HiddenMonitor.on = c.HiddenMonitor.on == true
        S.HiddenMonitor.interval = tonumber(c.HiddenMonitor.interval) or 5
        if c.HiddenMonitor.filter then S.HiddenMonitor.filter = c.HiddenMonitor.filter end
    end
    local sr2 = tonumber(c.ScanRange); if not sr2 or sr2 < 1000 then sr2 = 5e8 end
    S.ScanRange = sr2
    if c.SpawnPos then pcall(function() S.SpawnPos = Vector3.new(c.SpawnPos.X, c.SpawnPos.Y, c.SpawnPos.Z) end) end
    if c.ListFilter then S.ListFilter = c.ListFilter end
    if c.ListSort then S.ListSort = c.ListSort end
end
local function saveCfg() sw(CFG, cfgSer()) end
local function loadCfg()
    local r = sr(CFG); if not r or r == "" then return end
    local ok2, c = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 then cfgApply(c) end
end
local function saveProg()
    local l = {}; for k in pairs(S.Progress) do table.insert(l, k) end
    sw(PROG, HttpSvc:JSONEncode(l))
end
local function loadProg()
    local r = sr(PROG); if not r or r == "" then return end
    local ok2, l = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 and type(l) == "table" then for _, n in ipairs(l) do S.Progress[n] = true end end
end
loadCfg(); loadProg()
if S.ScanRange < 1000 then S.ScanRange = 5e8 end

-- ═══════════ KIND DETECT ═══════════
local KIND_INFO = {
    fruit={icon="🍎", color=Color3.fromRGB(250,204,21), name="Fruits"},
    egg={icon="🥚", color=Color3.fromRGB(250,204,21), name="Eggs"},
    prompt={icon="🔘", color=Color3.fromRGB(34,211,238), name="Prompt"},
    click={icon="👆", color=Color3.fromRGB(168,85,247), name="Click"},
    tool={icon="🛠", color=Color3.fromRGB(34,197,94), name="Tool"},
    touch={icon="👋", color=Color3.fromRGB(251,146,60), name="Touch"},
}
local PICKABLE_KINDS = {fruit=true, egg=true, prompt=true, click=true, tool=true, touch=true}

local function isEggStr(name)
    if type(name) ~= "string" then return false end
    return string.find(string.lower(name), "egg", 1, true) ~= nil
end
local function isFruitStr(name)
    if type(name) ~= "string" then return false end
    return string.find(string.lower(name), "fruit", 1, true) ~= nil
end
local function isFruitObject(o)
    if isFruitStr(o.Name) then return true end
    local cur = o.Parent; local depth = 0
    while cur and cur ~= WS and depth < 3 do
        if isFruitStr(cur.Name) then return true end
        cur = cur.Parent; depth = depth + 1
    end
    return false
end

local function readMeta(o)
    local meta = {tags={}}
    pcall(function()
        meta.value = o:GetAttribute("Value"); meta.fruitId = o:GetAttribute("FruitId")
        meta.itemType = o:GetAttribute("ItemType"); meta.isSpawned = o:GetAttribute("IsSpawned")
        meta.isFruit = o:GetAttribute("IsFruit"); meta.isEgg = o:GetAttribute("IsEgg")
        for _, tag in ipairs(CS:GetTags(o)) do table.insert(meta.tags, tag) end
        for _, c in ipairs(o:GetChildren()) do
            if c:IsA("StringValue") and (c.Name == "FruitId" or c.Name == "ItemType") then meta.fruitId = c.Value
            elseif c:IsA("NumberValue") and c.Name == "Value" then meta.value = c.Value
            elseif c:IsA("BoolValue") and c.Name == "IsSpawned" then meta.isSpawned = c.Value end
        end
    end)
    return meta
end

local function hasValueInside(model)
    if not model:IsA("Model") then return false end
    local ok2, r = pcall(function()
        for _, c in ipairs(model:GetChildren()) do
            if c:IsA("NumberValue") and c.Value > 0 then return true end
            if c:IsA("StringValue") and c.Value ~= "" and #c.Value >= 3 then return true end
        end
        return false
    end)
    return ok2 and r or false
end

local kindCache = setmetatable({}, {__mode = "k"})
local function detectKind(o)
    local cached = kindCache[o]
    if cached ~= nil then
        if cached == false then return nil end
        return cached[1], cached[2]
    end
    local ok2, k, a = pcall(function()
        if o == WS then return nil end
        local myChar = LP.Character
        if myChar and o:IsDescendantOf(myChar) then return nil end
        local bp = getBP(); if bp and o:IsDescendantOf(bp) then return nil end
        local meta = readMeta(o)
        if meta.isFruit == true or meta.itemType == "Fruit" then return "fruit", "attr:IsFruit" end
        if meta.isEgg == true or meta.itemType == "Egg" then return "egg", "attr:IsEgg" end
        for _, tag in ipairs(meta.tags) do
            local lt = customLower(tag)
            if string.find(lt, "fruit", 1, true) then return "fruit", "tag:fruit" end
            if string.find(lt, "egg", 1, true) then return "egg", "tag:egg" end
            if string.find(lt, "pickup", 1, true) then return "prompt", "tag:pickup" end
        end
        if o:IsA("Tool") then
            if isFruitObject(o) then return "fruit", "Fruit tool" end
            return "tool", "Tool"
        end
        if (o:IsA("Model") or o:IsA("BasePart")) and isFruitObject(o) then return "fruit", "Fruit" end
        if o:IsA("Model") and hasValueInside(o) and (meta.value or 0) > 0 then return "fruit", "Model+Value" end
        if isEggStr(o.Name) then return "egg", "egg name" end
        if not (o:IsA("Model") or o:IsA("BasePart")) then return nil end
        local prompt = o:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt then if prompt.Enabled or S.DeepScan then return "prompt", (prompt.ActionText or "?") end end
        local click = o:FindFirstChildWhichIsA("ClickDetector", true)
        if click then if click.Enabled ~= false or S.DeepScan then return "click", "Click" end end
        if o:IsA("BasePart") then
            if o:FindFirstChildWhichIsA("TouchTransmitter", true) or o:FindFirstChildWhichIsA("TouchInterest", true) then
                return "touch", "Touch"
            end
        end
        return nil
    end)
    if ok2 and k then kindCache[o] = {k, a}; return k, a end
    kindCache[o] = false; return nil
end

local locationCache = setmetatable({}, {__mode = "k"})
local function getLocation(o)
    local cached = locationCache[o]; if cached then return cached end
    local parts = {}; local cur = o.Parent
    while cur and cur ~= WS and cur ~= game and #parts < 2 do
        if cur:IsA("Folder") or cur:IsA("Model") then table.insert(parts, 1, cur.Name) end
        cur = cur.Parent
    end
    local result
    if #parts > 0 then result = table.concat(parts, "/")
    else
        local p = objPos(o)
        if p then
            local cx = math.floor(p.X / 1000) * 1000
            local cz = math.floor(p.Z / 1000) * 1000
            result = ("Zone %d,%d"):format(cx/1000, cz/1000)
        else result = "Unknown" end
    end
    locationCache[o] = result; return result
end

-- ═══════════ FILTERS / LoS / PRIORITY ═══════════
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function isBlocked(item)
    if not S.LoS then return false end
    local r = getRoot(); if not r or not item.pos then return false end
    local fl = {LP.Character}
    if item.obj and item.obj.Parent then table.insert(fl, item.obj) end
    rayParams.FilterDescendantsInstances = fl
    local dir = item.pos - r.Position
    local dist = dir.Magnitude
    if dist < 3 then return false end
    local hit = WS:Raycast(r.Position, dir.Unit * (dist - 2), rayParams)
    return hit ~= nil
end

local function checkContested(item)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local r = plr.Character:FindFirstChild("HumanoidRootPart")
            if r and (r.Position - item.pos).Magnitude < 12 then return true end
        end
    end
    return false
end

local function passesFilters(o)
    local f = S.Filters
    if not f then return true end
    if o:IsA("BasePart") then
        if f.MaxSize and f.MaxSize > 0 then
            local s = o.Size
            if math.max(s.X, s.Y, s.Z) > f.MaxSize then return false end
        end
        if f.MaxTransparency and f.MaxTransparency < 1 then
            if o.Transparency >= f.MaxTransparency then return false end
        end
        if f.OnlyAnchored and not o.Anchored then return false end
    end
    return true
end

local function calcPriority(item)
    local p = 0
    if item.hasPrompt then p = p + 10 end
    if item.kind == "fruit" then p = p + 15
    elseif item.kind == "egg" then p = p + 10
    elseif item.kind == "prompt" then p = p + 5
    elseif item.kind == "tool" then p = p + 3 end
    if S.Progress[item.key] then p = p - 20 end
    if S.DeadKeys[item.key] then p = p - 50 end
    if item.blocked then p = p - 15 end
    if item.contested then p = p - 10 end
    p = p - math.min((item.dist or 0) / 50, 20)
    if item.meta and item.meta.value then p = p + math.min(item.meta.value, 10) end
    if item.isNew then p = p + 5 end
    return math.floor(p)
end

local function recordSuccess(kind, method)
    if not S.SuccessByKind[kind] then S.SuccessByKind[kind] = {} end
    S.SuccessByKind[kind][method] = (S.SuccessByKind[kind][method] or 0) + 1
end
local function recordFail(key)
    S.FailCount[key] = (S.FailCount[key] or 0) + 1
    if S.FailCount[key] >= 3 then S.DeadKeys[key] = true end
end

-- ═══════════ CHEATS: NAMECALL HOOK (NEW) ═══════════
local function installNamecallHook()
    if S.Cheats.hookInstalled then return true end
    if not (API.hookmetamethod and API.getnamecallmethod and API.newcclosure) then
        S.Cheats.hookMethod = "unavailable"
        return false
    end
    local okH, errH = pcall(function()
        local oldNamecall
        oldNamecall = API.hookmetamethod(game, "__namecall", API.newcclosure(function(self, ...)
            local method = API.getnamecallmethod()
            local args = {...}

            -- DAMAGE MULTIPLIER: TakeDamage
            if method == "TakeDamage" and S.Cheats.DamageMult.on then
                if type(self) == "userdata" and self.IsA and self:IsA("Humanoid") then
                    local myHum = getHum()
                    if self ~= myHum then
                        local dmg = args[1]
                        if type(dmg) == "number" and dmg > 0 then
                            args[1] = dmg * S.Cheats.DamageMult.val
                            return oldNamecall(self, table.unpack(args))
                        end
                    end
                end
            end

            -- INSTANT KILL: TakeDamage → huge
            if method == "TakeDamage" and S.Cheats.InstantKill then
                if type(self) == "userdata" and self.IsA and self:IsA("Humanoid") then
                    local myHum = getHum()
                    if self ~= myHum then
                        return oldNamecall(self, 999999)
                    end
                end
            end

            -- MONEY MULT: FireServer / InvokeServer
            if (method == "FireServer" or method == "InvokeServer") and S.Cheats.MoneyMult.on then
                -- look for money-like args
                for i, a in ipairs(args) do
                    if type(a) == "number" and a > 0 and a < 1e9 then
                        local lowerName = ""
                        pcall(function() lowerName = customLower(self.Name or "") end)
                        if lowerName:find("money") or lowerName:find("coin") or lowerName:find("cash")
                            or lowerName:find("gold") or lowerName:find("gem") or lowerName:find("credit") then
                            args[i] = a * S.Cheats.MoneyMult.val
                        end
                    end
                end
            end

            return oldNamecall(self, table.unpack(args))
        end))
        _G.__KAISAR_V545._cheatThreads.hookRef = oldNamecall
        S.Cheats.hookInstalled = true
        S.Cheats.hookMethod = "namecall"
    end)
    if not okH then
        S.Cheats.hookMethod = "hook-failed: " .. tostring(errH)
        return false
    end
    return true
end

-- ═══════════ CHEATS: ATTACK SPEED ═══════════
local function startAttackSpeed()
    if S.Cheats.autoFireThread then
        pcall(function() task.cancel(S.Cheats.autoFireThread) end)
        S.Cheats.autoFireThread = nil
    end
    S.Cheats.autoFireThread = task.spawn(function()
        while S.Cheats.AttackSpeed.on do
            local ch = LP.Character
            if ch then
                for _, c in ipairs(ch:GetChildren()) do
                    if c:IsA("Tool") then
                        pcall(function() c:Activate() end)
                    end
                end
            end
            local delay = math.max(0.02, S.Cheats.AutoFire.interval / S.Cheats.AttackSpeed.val)
            task.wait(delay)
        end
    end)
    _G.__KAISAR_V545._cheatThreads.attackSpeed = S.Cheats.autoFireThread
end

local function stopAttackSpeed()
    if S.Cheats.autoFireThread then
        pcall(function() task.cancel(S.Cheats.autoFireThread) end)
        S.Cheats.autoFireThread = nil
    end
end

-- ═══════════ CHEATS: AUTO-FIRE ═══════════
local function startAutoFire()
    if S.Cheats.autoFireThread then
        pcall(function() task.cancel(S.Cheats.autoFireThread) end)
        S.Cheats.autoFireThread = nil
    end
    S.Cheats.autoFireThread = task.spawn(function()
        while S.Cheats.AutoFire.on do
            local ch = LP.Character
            if ch then
                for _, c in ipairs(ch:GetChildren()) do
                    if c:IsA("Tool") then
                        pcall(function() c:Activate() end)
                    end
                end
            end
            task.wait(S.Cheats.AutoFire.interval)
        end
    end)
    _G.__KAISAR_V545._cheatThreads.autoFire = S.Cheats.autoFireThread
end

local function stopAutoFire()
    if S.Cheats.autoFireThread then
        pcall(function() task.cancel(S.Cheats.autoFireThread) end)
        S.Cheats.autoFireThread = nil
    end
end

-- ═══════════ CHEATS: MONEY MULT ═══════════
local function startMoneyMult()
    if S.Cheats.moneyThread then
        pcall(function() task.cancel(S.Cheats.moneyThread) end)
        S.Cheats.moneyThread = nil
    end
    S.Cheats.moneyThread = task.spawn(function()
        while S.Cheats.MoneyMult.on do
            pcall(function()
                local ls = LP:FindFirstChild("leaderstats")
                if ls then
                    for _, stat in ipairs(ls:GetChildren()) do
                        local lowerName = customLower(stat.Name)
                        if lowerName:find("money") or lowerName:find("coin") or lowerName:find("cash")
                            or lowerName:find("gold") or lowerName:find("gem") or lowerName:find("credit") then
                            if stat:IsA("IntValue") or stat:IsA("NumberValue") then
                                local target = (stat.Value + 100) * S.Cheats.MoneyMult.val
                                if target > stat.Value then
                                    pcall(function() stat.Value = target end)
                                end
                            end
                        end
                    end
                end
            end)
            task.wait(0.5)
        end
    end)
    _G.__KAISAR_V545._cheatThreads.money = S.Cheats.moneyThread
end

local function stopMoneyMult()
    if S.Cheats.moneyThread then
        pcall(function() task.cancel(S.Cheats.moneyThread) end)
        S.Cheats.moneyThread = nil
    end
end

-- ═══════════ CHEATS: NO COOLDOWN ═══════════
local function applyNoCooldown()
    pcall(function()
        local ch = LP.Character
        if not ch then return end
        for _, c in ipairs(ch:GetChildren()) do
            if c:IsA("Tool") then
                -- try to zero out cooldown attributes
                pcall(function() c:SetAttribute("Cooldown", 0) end)
                pcall(function() c:SetAttribute("AttackCooldown", 0) end)
                pcall(function() c:SetAttribute("LastAttack", 0) end)
                -- sub values
                for _, sub in ipairs(c:GetDescendants()) do
                    if sub:IsA("NumberValue") and (sub.Name:lower():find("cool") or sub.Name:lower():find("delay")) then
                        pcall(function() sub.Value = 0 end)
                    end
                end
            end
        end
    end)
end

-- ═══════════ CHEATS: THROW BOOST ═══════════
local function boostVelocity(part)
    if not part or not part:IsA("BasePart") then return false end
    local v = part.AssemblyLinearVelocity
    local speed = v.Magnitude
    if speed < S.Cheats.ThrowBoost.minSpeed or speed > S.Cheats.ThrowBoost.maxSpeed then return false end
    local mult = S.Cheats.ThrowBoost.mult
    spcall(function()
        part.AssemblyLinearVelocity = v * mult
    end)
    S.Cheats.ThrowBoost.count = S.Cheats.ThrowBoost.count + 1
    return true
end

local function startThrowBoost()
    local conns = {}
    -- 1) Tool leaving Character = throw. Hook Character.ChildRemoved
    local ch = LP.Character
    if ch then
        local c = ch.ChildRemoved:Connect(function(o)
            if not S.Cheats.ThrowBoost.on then return end
            if o:IsA("Tool") then
                task.wait(0.05)  -- let game process throw
                local handle = o:FindFirstChild("Handle") or o:FindFirstChildWhichIsA("BasePart")
                if handle then boostVelocity(handle) end
                -- also boost all parts in the tool
                for _, p in ipairs(o:GetDescendants()) do
                    if p:IsA("BasePart") then boostVelocity(p) end
                end
            end
        end)
        table.insert(conns, c)
    end
    -- 2) WS.DescendantAdded → watch for new parts with velocity (projectiles)
    local c2 = WS.DescendantAdded:Connect(function(o)
        if not S.Cheats.ThrowBoost.on then return end
        task.defer(function()
            if o:IsA("BasePart") then
                task.wait(0.02)
                boostVelocity(o)
            elseif o:IsA("Model") and o.PrimaryPart then
                task.wait(0.02)
                boostVelocity(o.PrimaryPart)
            end
        end)
    end)
    table.insert(conns, c2)
    _G.__KAISAR_V545._boostConns = conns
end

local function stopThrowBoost()
    if _G.__KAISAR_V545._boostConns then
        for _, c in pairs(_G.__KAISAR_V545._boostConns) do
            pcall(function() c:Disconnect() end)
        end
        _G.__KAISAR_V545._boostConns = nil
    end
end

local function boostExistingParts()
    local count = 0
    spcall(function()
        for _, o in ipairs(WS:GetDescendants()) do
            if o:IsA("BasePart") then
                if boostVelocity(o) then count = count + 1 end
            end
        end
    end)
    return count
end

-- ═══════════ STATE MUTATORS (from v54.3) ═══════════
local function setSpeed(on, val)
    S.Speed.on = on; if val then S.Speed.val = val end
    untrack("speed")
    if not on then local h = getHum(); if h then spcall(function() h.WalkSpeed = 16 end) end; return end
    track("speed", RunService.Heartbeat:Connect(function()
        local h = getHum(); if h then spcall(function() h.WalkSpeed = S.Speed.val end) end
    end))
end
local function setJump(on, val)
    S.Jump.on = on; if val then S.Jump.val = val end
    untrack("jump")
    if not on then local h = getHum(); if h then spcall(function() h.UseJumpPower = true; h.JumpPower = 50 end) end; return end
    track("jump", RunService.Heartbeat:Connect(function()
        local h = getHum(); if h then spcall(function() h.UseJumpPower = true; h.JumpPower = S.Jump.val end) end
    end))
end
local function startGod()
    if S._conns.god then return end
    track("god", RunService.Heartbeat:Connect(function()
        if not S.God then return end
        local h = getHum(); if h then spcall(function() h.MaxHealth = math.huge; h.Health = h.MaxHealth end) end
    end))
end
local function stopGod() untrack("god") end

local function startFly()
    S.Fly.on = true; untrack("fly")
    track("fly", RunService.Heartbeat:Connect(function()
        if not S.Fly.on then return end
        local char = LP.Character; if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart"); if not hrp then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then spcall(function() hum.PlatformStand = true end) end
        local bv = hrp:FindFirstChild(BV_NAME)
        if not bv then
            bv = Instance.new("BodyVelocity"); bv.Name = BV_NAME
            bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge); bv.P = 12500; bv.Parent = hrp
        end
        local bg = hrp:FindFirstChild(BG_NAME)
        if not bg then
            bg = Instance.new("BodyGyro"); bg.Name = BG_NAME
            bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge); bg.P = 12500; bg.D = 100; bg.Parent = hrp
        end
        local cam = WS.CurrentCamera
        if cam then
            bg.CFrame = cam.CFrame
            local move = Vector3.zero
            if UIS:IsKeyDown(Enum.KeyCode.W) then move = move + cam.CFrame.LookVector end
            if UIS:IsKeyDown(Enum.KeyCode.S) then move = move - cam.CFrame.LookVector end
            if UIS:IsKeyDown(Enum.KeyCode.A) then move = move - cam.CFrame.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.D) then move = move + cam.CFrame.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
            if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then move = move - Vector3.new(0, 1, 0) end
            bv.Velocity = move.Magnitude > 0 and (move.Unit * S.Fly.speed) or Vector3.zero
        end
    end))
end
local function stopFly()
    S.Fly.on = false; untrack("fly")
    local char = LP.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local bv = hrp:FindFirstChild(BV_NAME); if bv then bv:Destroy() end
            local bg = hrp:FindFirstChild(BG_NAME); if bg then bg:Destroy() end
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then spcall(function() hum.PlatformStand = false end) end
    end
end

local function startNoclip()
    S.Noclip.on = true; untrack("noclip")
    track("noclip", RunService.Stepped:Connect(function()
        if not S.Noclip.on then return end
        local ch = LP.Character; if not ch then return end
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then spcall(function() p.CanCollide = false end) end
        end
    end))
end
local function stopNoclip()
    S.Noclip.on = false; untrack("noclip")
    local ch = LP.Character
    if ch then
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then spcall(function() p.CanCollide = true end) end
        end
    end
end

local function applyInvisible()
    local ch = LP.Character; if not ch then return end
    for _, p in ipairs(ch:GetDescendants()) do
        if p:IsA("BasePart") then spcall(function() p.LocalTransparencyModifier = 1; p.Transparency = 1 end)
        elseif p:IsA("Decal") then spcall(function() p.Transparency = 1 end) end
    end
end
local function startInvisible()
    S.Invisible.on = true; applyInvisible(); untrack("invis")
    track("invis", RunService.Heartbeat:Connect(function()
        if S.Invisible.on then applyInvisible() end
    end))
end
local function stopInvisible()
    S.Invisible.on = false; untrack("invis")
    local ch = LP.Character
    if ch then
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then spcall(function() p.LocalTransparencyModifier = 0; p.Transparency = 0 end)
            elseif p:IsA("Decal") then spcall(function() p.Transparency = 0 end) end
        end
    end
end

local function startFullbright()
    S.Fullbright.on = true
    if not S.Fullbright.saved then
        S.Fullbright.saved = {
            Ambient=Lighting.Ambient, OutdoorAmbient=Lighting.OutdoorAmbient,
            Brightness=Lighting.Brightness, ClockTime=Lighting.ClockTime,
            FogEnd=Lighting.FogEnd, GlobalShadows=Lighting.GlobalShadows,
        }
    end
    Lighting.Ambient = Color3.new(1,1,1); Lighting.OutdoorAmbient = Color3.new(1,1,1)
    Lighting.Brightness = 2; Lighting.ClockTime = 14
    Lighting.FogEnd = 100000; Lighting.GlobalShadows = false
end
local function stopFullbright()
    S.Fullbright.on = false
    if S.Fullbright.saved then
        local s = S.Fullbright.saved
        Lighting.Ambient = s.Ambient; Lighting.OutdoorAmbient = s.OutdoorAmbient
        Lighting.Brightness = s.Brightness; Lighting.ClockTime = s.ClockTime
        Lighting.FogEnd = s.FogEnd; Lighting.GlobalShadows = s.GlobalShadows
        S.Fullbright.saved = nil
    end
end

local function refreshPlayerESP()
    for _, hl in pairs(S.ESPPlayers.highlights) do
        if hl and hl.Parent then spcall(function() hl:Destroy() end) end
    end
    S.ESPPlayers.highlights = {}
    if not S.ESPPlayers.on then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local hl = Instance.new("Highlight")
            hl.FillColor = C.red; hl.OutlineColor = C.gold
            hl.FillTransparency = 0.55; hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = plr.Character
            local parented = false
            spcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
            if not parented then spcall(function() hl.Parent = PlayerGui end) end
            S.ESPPlayers.highlights[plr] = hl
        end
    end
end
local function startPlayerESP() S.ESPPlayers.on = true; refreshPlayerESP() end
local function stopPlayerESP() S.ESPPlayers.on = false; refreshPlayerESP() end
track("espPlayerAdded", Players.PlayerAdded:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))
track("espPlayerRemoving", Players.PlayerRemoving:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))

local refreshItemESP
local function startItemESP() S.ItemESP.on = true; if refreshItemESP then refreshItemESP() end end
local function stopItemESP() S.ItemESP.on = false; if refreshItemESP then refreshItemESP() end end

local function startFreecam()
    local cam = WS.CurrentCamera; if not cam then return end
    S.Freecam.on = true
    S.Freecam.savedType = cam.CameraType; S.Freecam.savedCF = cam.CFrame
    S.Freecam.pos = cam.CFrame.Position; S.Freecam.rot = cam.CFrame
    cam.CameraType = Enum.CameraType.Scriptable
    untrack("freecam"); untrack("freecamMouse")
    track("freecam", RunService.RenderStepped:Connect(function(dt)
        if not S.Freecam.on then return end
        local cam2 = WS.CurrentCamera; if not cam2 then return end
        local move = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W) then move = move + S.Freecam.rot.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then move = move - S.Freecam.rot.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then move = move - S.Freecam.rot.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then move = move + S.Freecam.rot.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then move = move - Vector3.new(0, 1, 0) end
        if move.Magnitude > 0 then S.Freecam.pos = S.Freecam.pos + move.Unit * 80 * dt end
        S.Freecam.rot = CFrame.new(S.Freecam.pos) * (S.Freecam.rot - S.Freecam.rot.Position)
        cam2.CFrame = S.Freecam.rot
    end))
    track("freecamMouse", UIS.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement then
            local d = input.Delta
            S.Freecam.rot = S.Freecam.rot * CFrame.Angles(-d.Y * 0.005, -d.X * 0.005, 0)
        end
    end))
end
local function stopFreecam()
    S.Freecam.on = false
    untrack("freecam"); untrack("freecamMouse")
    local cam = WS.CurrentCamera
    if cam and S.Freecam.savedType then
        cam.CameraType = S.Freecam.savedType
        if S.Freecam.savedCF then cam.CFrame = S.Freecam.savedCF end
    end
end

local function startAntiVoid()
    S.AntiVoid.on = true; untrack("antivoid")
    track("antivoid", RunService.Heartbeat:Connect(function()
        if not S.AntiVoid.on then return end
        local r = getRoot()
        if r and r.Position.Y < -500 and S.SpawnPos then
            spcall(function() r.CFrame = CFrame.new(S.SpawnPos + Vector3.new(0, 5, 0)) end)
            spcall(function() r.AssemblyLinearVelocity = Vector3.zero end)
        end
    end))
end
local function stopAntiVoid() S.AntiVoid.on = false; untrack("antivoid") end

local function startClickTP()
    S.ClickTP.on = true
    local mouse = LP:GetMouse()
    untrack("clicktp")
    track("clicktp", mouse.Button1Down:Connect(function()
        if not S.ClickTP.on then return end
        local ok2, focus = pcall(function() return UIS:GetFocusedTextBox() end)
        if ok2 and focus then return end
        local target = mouse.Hit
        if target then
            local r = getRoot()
            if r then
                spcall(function() r.CFrame = target + Vector3.new(0, 3, 0) end)
                spcall(function() r.AssemblyLinearVelocity = Vector3.zero end)
                sound(SFX.tp)
            end
        end
    end))
end
local function stopClickTP() S.ClickTP.on = false; untrack("clicktp") end

local function startSpectate(targetPlayer)
    if not targetPlayer or not targetPlayer.Character then return end
    local hum = targetPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    S.Spectate.on = true; S.Spectate.target = targetPlayer
    local cam = WS.CurrentCamera
    if cam then cam.CameraSubject = hum; cam.CameraType = Enum.CameraType.Custom end
end
local function stopSpectate()
    S.Spectate.on = false; S.Spectate.target = nil
    local cam = WS.CurrentCamera; local hum = getHum()
    if cam and hum then cam.CameraSubject = hum; cam.CameraType = Enum.CameraType.Custom end
end

local function startAntiRagdoll()
    S.AntiRagdoll.on = true; untrack("ragdoll")
    track("ragdoll", RunService.Heartbeat:Connect(function()
        if not S.AntiRagdoll.on then return end
        local hum = getHum()
        if hum then
            if hum.PlatformStand then spcall(function() hum.PlatformStand = false end) end
            spcall(function()
                local state = hum:GetState()
                if state == Enum.HumanoidStateType.Physics or state == Enum.HumanoidStateType.Ragdoll then
                    hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                end
            end)
        end
    end))
end
local function stopAntiRagdoll() S.AntiRagdoll.on = false; untrack("ragdoll") end

local function applyCharScale()
    local ch = LP.Character; if not ch then return end
    local hum = ch:FindFirstChildOfClass("Humanoid"); if not hum then return end
    local s = S.CharScale.val
    spcall(function() hum.BodyHeightScale.Value = s end)
    spcall(function() hum.BodyWidthScale.Value = s end)
    spcall(function() hum.BodyDepthScale.Value = s end)
    spcall(function() hum.HeadScale.Value = s end)
end
local function startCharScale()
    S.CharScale.on = true; applyCharScale(); untrack("scale")
    track("scale", RunService.Heartbeat:Connect(function()
        if S.CharScale.on then applyCharScale() end
    end))
end
local function stopCharScale()
    S.CharScale.on = false; untrack("scale")
    S.CharScale.val = 1; applyCharScale()
end

local function tpToPlayer(plr)
    if not plr or not plr.Character then return end
    local theirRoot = plr.Character:FindFirstChild("HumanoidRootPart")
    if not theirRoot then return end
    local r = getRoot(); if not r then return end
    spcall(function()
        r.CFrame = theirRoot.CFrame + Vector3.new(0, 0, 3)
        r.AssemblyLinearVelocity = Vector3.zero
    end)
    sound(SFX.tp)
end
local function flingPlayers()
    local myChar = LP.Character; if not myChar then return end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart"); if not myRoot then return end
    local count = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local theirRoot = plr.Character:FindFirstChild("HumanoidRootPart")
            if theirRoot and (theirRoot.Position - myRoot.Position).Magnitude < 30 then
                spcall(function()
                    theirRoot.AssemblyLinearVelocity = Vector3.new(
                        math.random(-1, 1) * 1500, 1500, math.random(-1, 1) * 1500)
                end)
                count = count + 1
            end
        end
    end
    return count
end

local function tpTo(p)
    if not p or not getRoot() then return false end
    local r = getRoot(); if not r then return false end
    S.Det.lastTP = tick()
    spcall(function()
        r.CFrame = CFrame.new(p)
        r.AssemblyLinearVelocity = Vector3.zero
        r.AssemblyAngularVelocity = Vector3.zero
    end)
    return true
end

local function detectSpawnLoc()
    local sp = WS:FindFirstChildOfClass("SpawnLocation")
    if sp then return sp.Position end
    for _, d in ipairs(WS:GetDescendants()) do
        if d:IsA("SpawnLocation") then return d.Position end
    end
end
local function rememberSpawn()
    local r = getRoot()
    if r then S.SpawnPos = r.Position; saveCfg(); return true end
    return false
end
local function autoSpawn(silent)
    local p = detectSpawnLoc()
    if not p then local r = getRoot(); if r then p = r.Position end end
    if p then S.SpawnPos = p; saveCfg(); return true end
    return false
end

local gui, tpFlash, tpBurst, diagPanel, diagText

local function screenPulse(col, big)
    spcall(function()
        local startSize = big and 120 or 80
        local endSize = big and 700 or 520
        local ring = mk("Frame", {
            Size = UDim2.new(0, startSize, 0, startSize),
            Position = UDim2.new(0.5, -startSize/2, 0.5, -startSize/2),
            BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 151
        }, gui)
        round(ring, startSize/2)
        local s = stroke(ring, col or C.cyan, big and 6 or 4, 0)
        TweenSvc:Create(ring, TweenInfo.new(big and 0.75 or 0.55, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.new(0, endSize, 0, endSize),
            Position = UDim2.new(0.5, -endSize/2, 0.5, -endSize/2),
        }):Play()
        if s then TweenSvc:Create(s, TweenInfo.new(big and 0.75 or 0.55), {Transparency = 1}):Play() end
        task.delay(big and 0.85 or 0.65, function() if ring then ring:Destroy() end end)
    end)
end
local function visualGrabBurst()
    spcall(function()
        if not tpBurst then return end
        tpBurst.BackgroundColor3 = C.green
        tpBurst.BackgroundTransparency = 0.25
        TweenSvc:Create(tpBurst, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            {BackgroundTransparency = 1}):Play()
    end)
    screenPulse(C.green, true)
end

local function forceTPSpawn(silent, isGrab, channel)
    if not S.SpawnPos then if not autoSpawn(silent) then return false end end
    local spawnPos = S.SpawnPos + Vector3.new(0, 3, 0)
    S.Det.lastTP = tick()
    local char = LP.Character
    if char then spcall(function() char:PivotTo(CFrame.new(spawnPos)) end) end
    local r = getRoot()
    if r then
        spcall(function()
            r.CFrame = CFrame.new(spawnPos)
            r.AssemblyLinearVelocity = Vector3.zero
            r.AssemblyAngularVelocity = Vector3.zero
        end)
    end
    S.TPCount = S.TPCount + 1
    S.ScanStats.tpBackCount = S.ScanStats.tpBackCount + 1
    S._lastEventText = ("↩ spawn (%s)"):format(channel or "manual")
    if not silent then
        if isGrab then visualGrabBurst(); sound(SFX.ok)
        else screenPulse(C.cyan, false); sound(SFX.spawn) end
    end
    return true
end

track("charAdded", LP.CharacterAdded:Connect(function()
    task.wait(0.6)
    if S.God then startGod() end
    if not S.SpawnPos then autoSpawn() end
    if S.Invisible.on then task.wait(0.3); applyInvisible() end
    if S.CharScale.on then task.wait(0.3); applyCharScale() end
    if S.Cheats.ThrowBoost.on then task.defer(startThrowBoost) end
end))
task.delay(1, function() if S.God then startGod() end end)

-- ═══════════ SCAN ENGINE ═══════════
local function scanAllProgressive(onProgress)
    local t0 = tick()
    S.Items = {}
    S.ScanStats.byKind = {fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0}
    local r = getRoot(); if not r then return 0 end
    local myPos = r.Position
    local candidates = {}; local seen = {}
    spcall(function()
        for _, tag in ipairs(CS:GetTags()) do
            for _, o in ipairs(CS:GetTagged(tag)) do
                if o and o.Parent and not seen[o] then seen[o] = true; table.insert(candidates, o) end
            end
        end
    end)
    local desc_ok, desc = pcall(function() return WS:GetDescendants() end)
    if desc_ok and desc then
        for _, o in ipairs(desc) do
            if not seen[o] then seen[o] = true; table.insert(candidates, o) end
        end
    end
    local total = #candidates
    S.ScanStats.lastScanTotal = total
    local found = 0
    local myChar = LP.Character; local bp = getBP()
    local skipRoots = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then table.insert(skipRoots, plr.Character) end
    end
    local locationSet = {}
    for i = 1, total do
        local o = candidates[i]
        spcall(function()
            if o == WS then return end
            if myChar and o:IsDescendantOf(myChar) then return end
            if bp and o:IsDescendantOf(bp) then return end
            for _, sr0 in ipairs(skipRoots) do if o:IsDescendantOf(sr0) then return end end
            if not passesFilters(o) then return end
            local kind, action = detectKind(o)
            if not kind or not PICKABLE_KINDS[kind] then return end
            local p = objPos(o); if not p then return end
            local d = (p - myPos).Magnitude
            if d > S.ScanRange then return end
            local loc = getLocation(o); local meta = readMeta(o)
            local key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
            table.insert(S.Items, {
                obj=o, pos=p, dist=d, name=o.Name, key=key, kind=kind, action=action,
                location=loc, meta=meta,
                hasPrompt = o:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil,
            })
            found = found + 1
            if S.ScanStats.byKind[kind] then S.ScanStats.byKind[kind] = S.ScanStats.byKind[kind] + 1 end
            locationSet[loc] = true
        end)
        if i % 200 == 0 then
            S.ScanStats.lastScanProgress = i; S.ScanStats.lastScanFound = found
            if onProgress then spcall(onProgress, i, total, found) end
            task.wait()
        end
    end
    local newMap = {}
    for _, it in ipairs(S.Items) do newMap[it.key] = it end
    local prevMap = S.ItemsPrev
    S.NewKeys = {}; S.GoneCount = 0
    for k in pairs(newMap) do if not prevMap[k] then S.NewKeys[k] = true end end
    for k in pairs(prevMap) do if not newMap[k] then S.GoneCount = S.GoneCount + 1 end end
    S.ItemsPrev = newMap
    table.sort(S.Items, function(a, b) return a.dist < b.dist end)
    for i, item in ipairs(S.Items) do
        if i <= 60 then
            item.isNew = S.NewKeys[item.key] == true
            item.blocked = isBlocked(item)
            item.contested = checkContested(item)
        else
            item.isNew = S.NewKeys[item.key] == true
            item.blocked = false; item.contested = false
        end
        item.priority = calcPriority(item)
    end
    local locCount = 0; local hotspotLoc, hotspotCnt = "", 0
    local locCountMap = {}
    for loc in pairs(locationSet) do locCount = locCount + 1; locCountMap[loc] = 0 end
    for _, it in ipairs(S.Items) do
        local l = it.location or "Unknown"
        locCountMap[l] = (locCountMap[l] or 0) + 1
    end
    for loc, cnt in pairs(locCountMap) do
        if cnt > hotspotCnt then hotspotCnt = cnt; hotspotLoc = loc end
    end
    S.Hotspot.location = hotspotLoc; S.Hotspot.count = hotspotCnt
    S.ScanStats.locations = locCount
    table.sort(S.Items, function(a, b) return a.dist > b.dist end)
    S.ScanStats.objects = total; S.ScanStats.found = found
    S.Prof.scanMs = (tick() - t0) * 1000
    S.Prof.lastScanAt = tick()
    S.ScanStats.lastScanProgress = total; S.ScanStats.lastScanFound = found
    if onProgress then spcall(onProgress, total, total, found) end
    return found
end

local function grabAndVerify(o, holdBarFrame, holdBarFill)
    if not o or not o.Parent then return false, "gone" end
    if not isAlive() then return false, "dead" end
    local now = tick()
    local minGap = jitter(S.Det.PromptCooldown, 0.4)
    if now - S.Det.lastPrompt < minGap then task.wait(minGap - (now - S.Det.lastPrompt)) end
    S.Det.lastPrompt = tick()
    local tpHappened = false
    local function tpBackIfPossible(channel)
        if tpHappened or not S.SpawnPos then return end
        tpHappened = true
        spcall(function() forceTPSpawn(false, true, channel or "grab") end)
    end
    local prompts = {}
    spcall(function()
        for _, d in ipairs(o:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled then table.insert(prompts, d) end
        end
        if o:IsA("BasePart") then
            local p = o:FindFirstChildOfClass("ProximityPrompt")
            if p and p.Enabled and not table.find(prompts, p) then table.insert(prompts, p) end
        end
    end)
    if #prompts > 0 then
        for _, prompt in ipairs(prompts) do
            if not prompt.Parent or not prompt.Enabled then continue end
            local target = prompt.Parent
            if not target:IsA("BasePart") then
                target = o:IsA("BasePart") and o or o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
            end
            if target and target:IsA("BasePart") then
                local root = getRoot()
                if root then
                    local maxAct = prompt.MaxActivationDistance or 10
                    local yOff = maxAct < 3 and 0.5 or 1.5
                    spcall(function()
                        root.CFrame = CFrame.new(target.Position + Vector3.new(0, yOff, 0))
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.AssemblyAngularVelocity = Vector3.zero
                    end)
                    task.wait(0.08)
                end
            end
            local holdDur = math.clamp(prompt.HoldDuration or 0.5, 0.1, 15)
            local activated = false
            if API.fireproximityprompt then
                spcall(function() fireproximityprompt(prompt) end)
                task.wait(0.25)
                if not prompt.Parent or not prompt.Enabled then activated = true; tpBackIfPossible("grab-prompt") end
            end
            if not activated and prompt.Parent and prompt.Enabled then
                spcall(function() prompt:InputHoldBegin() end)
                if holdBarFrame and holdBarFill then
                    holdBarFrame.Visible = true; holdBarFill.Size = UDim2.new(0, 0, 1, 0)
                end
                local startT = tick()
                local maxWait = holdDur + 0.5
                while tick() - startT < maxWait do
                    if not prompt.Parent or not prompt.Enabled then activated = true; break end
                    local pct = math.min(1, (tick() - startT) / holdDur)
                    if holdBarFill then spcall(function() holdBarFill.Size = UDim2.new(pct, 0, 1, 0) end) end
                    task.wait(0.03)
                end
                spcall(function() prompt:InputHoldEnd() end)
                if holdBarFrame then holdBarFrame.Visible = false end
                task.wait(0.15)
                if activated then tpBackIfPossible("grab-hold"); break end
            end
        end
        if #prompts > 0 then return true, "prompt" end
    end
    local clicks = {}
    spcall(function()
        for _, d in ipairs(o:GetDescendants()) do
            if d:IsA("ClickDetector") and d.Enabled ~= false then table.insert(clicks, d) end
        end
    end)
    if #clicks > 0 and API.fireclickdetector then
        for _, cd in ipairs(clicks) do spcall(function() fireclickdetector(cd, 10) end); task.wait(0.1) end
        task.wait(0.3); tpBackIfPossible("grab-click"); return true, "click"
    end
    if API.firetouchinterest then
        local myChar = LP.Character
        if myChar then
            local myPart = myChar:FindFirstChild("HumanoidRootPart") or myChar:FindFirstChildWhichIsA("BasePart")
            if myPart then
                spcall(function() firetouchinterest(o, myPart, 0) end)
                task.wait(0.05)
                spcall(function() firetouchinterest(o, myPart, 1) end)
                task.wait(0.15); tpBackIfPossible("grab-touch"); return true, "touch"
            end
        end
    end
    return false, "no-path"
end

local function stealOne(item, holdBarFrame, holdBarFill)
    if not item or not item.obj or not item.obj.Parent then return false, "gone" end
    if not getRoot() then return false, "no-root" end
    if not S.SpawnPos then autoSpawn() end
    if not S.SpawnPos then return false, "no-spawn" end
    sound(SFX.tp)
    tpTo(item.pos + Vector3.new(0, 2, 0))
    task.wait(0.05)
    local okG, why = grabAndVerify(item.obj, holdBarFrame, holdBarFill)
    task.wait(0.25)
    local kindInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
    if okG then
        S.Total = S.Total + 1; S.SessionTaken = S.SessionTaken + 1
        if not S.Progress[item.key] then S.Progress[item.key] = true; saveProg() end
        recordSuccess(item.kind, why)
        return true, kindInfo
    else
        recordFail(item.key); return false, why
    end
end

-- ═══════════ UI BUILD ═══════════
gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
gui.Parent = PlayerGui; gui.IgnoreGuiInset = true
_G.__KAISAR_V545._gui = gui

tpFlash = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 150 }, gui)
tpBurst = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.green, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 152 }, gui)

local function getAdornee(item)
    local o = item.obj
    if not o or not o.Parent then return nil end
    if o:IsA("BasePart") then return o end
    if o:IsA("Model") then return o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart") end
    if o:IsA("Tool") then return o:FindFirstChild("Handle") or o:FindFirstChildWhichIsA("BasePart") end
    return nil
end

refreshItemESP = function()
    for _, hl in pairs(S.ItemESP.highlights) do
        if hl and hl.Parent then pcall(function() hl:Destroy() end) end
    end
    S.ItemESP.highlights = {}
    for _, bb in pairs(S.ItemESP.billboards) do
        if bb and bb.Parent then pcall(function() bb:Destroy() end) end
    end
    S.ItemESP.billboards = {}
    if not S.ItemESP.on then return end
    for _, item in ipairs(S.Items) do
        if not item.obj or not item.obj.Parent then continue end
        local kInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
        local taken = S.Progress[item.key] == true
        local hl = Instance.new("Highlight")
        hl.FillColor = taken and C.green or (item.isNew and C.cyan or kInfo.color)
        hl.OutlineColor = item.contested and C.red or C.gold
        hl.FillTransparency = 0.55; hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Adornee = item.obj
        local parented = false
        pcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
        if not parented then pcall(function() hl.Parent = PlayerGui end) end
        S.ItemESP.highlights[item.key] = hl
        local adornee = getAdornee(item)
        if adornee and adornee:IsA("BasePart") then
            local bg = Instance.new("BillboardGui")
            bg.Adornee = adornee; bg.Size = UDim2.new(0, 120, 0, 36)
            bg.AlwaysOnTop = true; bg.StudsOffset = Vector3.new(0, 3, 0)
            bg.MaxDistance = 500; bg.LightInfluence = 0
            local nameLbl = Instance.new("TextLabel")
            nameLbl.Size = UDim2.new(1, 0, 0.55, 0); nameLbl.BackgroundTransparency = 1
            nameLbl.Text = (item.isNew and "🆕 " or "") .. item.name
            nameLbl.TextColor3 = taken and C.green or (item.contested and C.red or kInfo.color)
            nameLbl.TextStrokeTransparency = 0; nameLbl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
            nameLbl.Font = Enum.Font.GothamBold; nameLbl.TextSize = 10
            nameLbl.TextTruncate = Enum.TextTruncate.AtEnd; nameLbl.Parent = bg
            local distLbl = Instance.new("TextLabel")
            distLbl.Size = UDim2.new(1, 0, 0.45, 0); distLbl.Position = UDim2.new(0, 0, 0.55, 0)
            distLbl.BackgroundTransparency = 1
            distLbl.Text = fmtDist(item.dist) .. "  ·  p" .. (item.priority or 0)
            distLbl.TextColor3 = C.cyan
            distLbl.TextStrokeTransparency = 0; distLbl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
            distLbl.Font = Enum.Font.GothamBold; distLbl.TextSize = 9; distLbl.Parent = bg
            bg.Parent = gui
            S.ItemESP.billboards[item.key] = bg
        end
    end
end

diagPanel = mk("Frame", {
    Size = UDim2.new(0, 400, 0, 130),
    Position = UDim2.new(1, -410, 1, -140),
    BackgroundColor3 = C.bgDeep, BackgroundTransparency = 0.15,
    BorderSizePixel = 0, ZIndex = 165, Visible = true,
}, gui)
round(diagPanel, 8); stroke(diagPanel, C.green, 2, 0)
diagText = mk("TextLabel", {
    Size = UDim2.new(1, -16, 1, -16), Position = UDim2.new(0, 8, 0, 8),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.green,
    Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, RichText = true, ZIndex = 166,
}, diagPanel)

task.spawn(function()
    while true do
        task.wait(0.3)
        if not diagPanel or not diagPanel.Parent then break end
        if not S.Debug then spcall(function() diagPanel.Visible = false end); continue end
        spcall(function() diagPanel.Visible = true end)
        local spawnTxt = S.SpawnPos and ("%.0f,%.0f"):format(S.SpawnPos.X, S.SpawnPos.Z) or "NIL"
        local flags = ""
        if S.Noclip.on then flags = flags.."NC " end
        if S.Invisible.on then flags = flags.."INV " end
        if S.Fullbright.on then flags = flags.."FB " end
        if S.Freecam.on then flags = flags.."FC " end
        if S.Fly.on then flags = flags.."FLY " end
        if S.ESPPlayers.on then flags = flags.."ESP " end
        if S.ItemESP.on then flags = flags.."IESP " end
        if S.Cheats.DamageMult.on then flags = flags.."DMG×"..S.Cheats.DamageMult.val.." " end
        if S.Cheats.AttackSpeed.on then flags = flags.."AS×"..S.Cheats.AttackSpeed.val.." " end
        if S.Cheats.MoneyMult.on then flags = flags.."MNY×"..S.Cheats.MoneyMult.val.." " end
        if S.Cheats.NoCooldown.on then flags = flags.."NOCD " end
        if S.Cheats.AutoFire.on then flags = flags.."AFIRE " end
        if S.Cheats.InstantKill then flags = flags.."IK " end
        if S.Cheats.ThrowBoost.on then flags = flags.."TB×"..S.Cheats.ThrowBoost.mult.." " end
        if S.HiddenMonitor.on then flags = flags.."MON " end
        if flags == "" then flags = "—" end
        local bk = S.ScanStats.byKind
        spcall(function()
            diagText.Text = ('TP:#%d ↩#%d | 📍%s | 👤items:%d | 🗺️%d loc\n<font color="#facc15">%s</font>\n<font color="#22d3ee">🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d</font>\n<font color="#a0a0b8">hook: %s · scan %.1fms</font>'):format(
                S.TPCount, S.ScanStats.tpBackCount, spawnTxt, #S.Items, S.ScanStats.locations,
                flags,
                bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0, bk.tool or 0, bk.touch or 0,
                S.Cheats.hookMethod, S.Prof.scanMs
            )
        end)
    end
end)

local holdBarFrame = mk("Frame", {
    Size = UDim2.new(0, 300, 0, 14), Position = UDim2.new(0.5, -150, 1, -80),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 160, Visible = false,
}, gui)
round(holdBarFrame, 7); stroke(holdBarFrame, C.cyan, 2, 0)
local holdBarFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.cyan,
    BorderSizePixel = 0, ZIndex = 161 }, holdBarFrame)
round(holdBarFill, 7); grad(holdBarFill, C.cyan, C.green, 0)
mk("TextLabel", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, -1, -6),
    BackgroundTransparency = 1, Text = "HOLD E", TextColor3 = C.cyan,
    Font = Enum.Font.GothamBlack, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 161 }, holdBarFrame)

local loadOverlay = mk("Frame", {
    Size = UDim2.new(1,0,1,0), BackgroundColor3 = Color3.fromRGB(0,0,0),
    BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = 200, Visible = false,
}, gui)
local loadCard = mk("Frame", {
    Size = UDim2.new(0, 380, 0, 230), Position = UDim2.new(0.5, -190, 0.5, -115),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 201,
}, loadOverlay)
round(loadCard, 16); stroke(loadCard, C.accent, 2, 0)
mk("TextLabel", { Size = UDim2.new(0, 50, 0, 50), Position = UDim2.new(0, 20, 0, 24),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "🔍", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBlack, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 203 }, loadCard)
mk("TextLabel", { Size = UDim2.new(1, -90, 0, 26), Position = UDim2.new(0, 82, 0, 26),
    BackgroundTransparency = 1, Text = "Scanning...", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadProgBg = mk("Frame", { Size = UDim2.new(1, -40, 0, 10), Position = UDim2.new(0, 20, 0, 100),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 203 }, loadCard)
round(loadProgBg, 5)
local loadProgFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 204 }, loadProgBg)
round(loadProgFill, 5); gradTri(loadProgFill, C.green, C.cyan, C.accent, 0)
local loadCount = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 20), Position = UDim2.new(0, 20, 0, 120),
    BackgroundTransparency = 1, Text = "0 / 0", TextColor3 = C.text,
    Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadFound = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 20), Position = UDim2.new(0, 20, 0, 140),
    BackgroundTransparency = 1, Text = "Found: 0", TextColor3 = C.gold,
    Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)

local function showLoadOverlay()
    spcall(function()
        loadOverlay.Visible = true; loadOverlay.BackgroundTransparency = 0.4
        loadProgFill.Size = UDim2.new(0, 0, 1, 0); loadCount.Text = "0 / 0"; loadFound.Text = "Found: 0"
    end)
end
local function updateLoadProgress(i, total, found)
    spcall(function()
        local pct = total > 0 and (i/total) or 0
        loadProgFill.Size = UDim2.new(pct, 0, 1, 0)
        loadCount.Text = ("%d / %d  (%.0f%%)"):format(i, total, pct*100)
        loadFound.Text = ("Found: %d"):format(found)
    end)
end
local function hideLoadOverlay() spcall(function() loadOverlay.Visible = false end) end

-- ═══════════ MAIN WINDOW ═══════════
local WIN_W, WIN_H = 560, 820
local COLL_W, COLL_H = 280, 54

local winX = S.WinXSaved and S.WinX or 100
local winY = S.WinYSaved and S.WinY or 100
local win = mk("Frame", {
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0, winX, 0, winY),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true,
    ClipsDescendants = true, ZIndex = 1,
}, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = C.card,
    BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 16)
local accentBar = mk("Frame", { Size = UDim2.new(1, -4, 0, 3), Position = UDim2.new(0, 2, 0, 0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.cyan, 0)

local logoF = mk("Frame", { Size = UDim2.new(0, 38, 0, 38), Position = UDim2.new(0, 12, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 11); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 21, ZIndex = 4 }, logoF)

mk("TextLabel", { Size = UDim2.new(0, 200, 0, 20), Position = UDim2.new(0, 60, 0, 8),
    BackgroundTransparency = 1, Text = "KAISAR", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

local verBadge = mk("TextLabel", { Size = UDim2.new(0, 46, 0, 14), Position = UDim2.new(0, 130, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v54.5", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, header)
round(verBadge, 4)

local liveStatus = mk("TextLabel", { Size = UDim2.new(1, -80, 0, 14), Position = UDim2.new(0, 60, 0, 30),
    BackgroundTransparency = 1, Text = "Ready", TextColor3 = C.cyan,
    Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

local setMinimized
local function mkHeaderBtn(text, x, cb)
    local b = mk("TextButton", { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, x, 0.5, -13),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false, Active = true, ZIndex = 4 }, header)
    round(b, 7); stroke(b, C.border, 1)
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
local minBtn = mkHeaderBtn("−", -60, function() setMinimized(not S.Minimized) end)
local closeBtn = mkHeaderBtn("✕", -30, function()
    saveCfg()
    stopAttackSpeed(); stopAutoFire(); stopMoneyMult(); stopThrowBoost()
    if S.HiddenMonitor.on then pcall(function() S.HiddenMonitor.on = false end) end
    if S.HiddenMonitor.connAdded then pcall(function() S.HiddenMonitor.connAdded:Disconnect() end) end
    if S.HiddenMonitor.connRemoving then pcall(function() S.HiddenMonitor.connRemoving:Disconnect() end) end
    if S.HiddenMonitor.thread then pcall(function() task.cancel(S.HiddenMonitor.thread) end) end
    gui:Destroy()
    disconnectAll()
end)
closeBtn.BackgroundColor3 = C.red

local progBg = mk("Frame", { Size = UDim2.new(1, -20, 0, 4), Position = UDim2.new(0, 10, 0, 56),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 3 }, header)
round(progBg, 2)
local progressBar = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 4 }, progBg)
round(progressBar, 2); gradTri(progressBar, C.green, C.cyan, C.accent, 0)

local TAB_COUNT = 5
local tabBar = mk("Frame", { Size = UDim2.new(1, -20, 0, 34), Position = UDim2.new(0, 10, 0, 66),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(tabBar, 10); stroke(tabBar, C.border, 1, 0.4); pad(tabBar, 4)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 3), VerticalAlignment = Enum.VerticalAlignment.Center }, tabBar)

local tabFrames, tabButtons = {}, {}
local contentHost = mk("Frame", { Size = UDim2.new(1, -16, 1, -108), Position = UDim2.new(0, 8, 0, 104),
    BackgroundTransparency = 1, ZIndex = 2 }, win)

local function makeScroll()
    local sf = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.accent, ZIndex = 2, Visible = false }, contentHost)
    pcall(function() sf.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, sf)
    return sf
end

local closeLocationDropdown
local closeSortDropdown
local function switchTab(name)
    S.ActiveTab = name
    for k, f in pairs(tabFrames) do f.Visible = (k == name) end
    for k, b in pairs(tabButtons) do
        spcall(function()
            if k == name then tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
            else tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.card2, TextColor3 = C.text2}) end
        end)
    end
    if closeLocationDropdown then spcall(closeLocationDropdown) end
    if closeSortDropdown then spcall(closeSortDropdown) end
end
local function addTab(name, label, icon)
    local btn = mk("TextButton", { Size = UDim2.new(1/TAB_COUNT, -3, 1, 0),
        BackgroundColor3 = C.card2, BorderSizePixel = 0,
        Text = (icon or "").." "..label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, Active = true, ZIndex = 3 }, tabBar)
    round(btn, 6)
    btn.MouseButton1Click:Connect(function() switchTab(name) end)
    tabButtons[name] = btn
    local sf = makeScroll(); tabFrames[name] = sf
    return sf
end

local tabFarm = addTab("farm", "Farm", "🔍")
local tabThrow = addTab("throw", "Throw", "🤾")
local tabCheats = addTab("cheats", "Cheats", "💀")
local tabQuick = addTab("quick", "Quick", "⚡")
local tabAdmin = addTab("admin", "Admin", "👑")

setMinimized = function(v)
    S.Minimized = v
    if v then
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, COLL_W, 0, COLL_H)})
        contentHost.Visible = false; tabBar.Visible = false
        logoF.Visible = false; verBadge.Visible = false; progBg.Visible = false
        minBtn.Text = "+"
    else
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, WIN_W, 0, WIN_H)})
        contentHost.Visible = true; tabBar.Visible = true
        logoF.Visible = true; verBadge.Visible = true; progBg.Visible = true
        minBtn.Text = "−"
    end
end

do
    local drag, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = true; ds = i.Position; sp = win.Position end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 and drag then
            drag = false
            S.WinX = win.Position.X.Offset; S.WinY = win.Position.Y.Offset
            S.WinXSaved = true; S.WinYSaved = true
            saveCfg()
            if closeLocationDropdown then spcall(closeLocationDropdown) end
            if closeSortDropdown then spcall(closeSortDropdown) end
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end)
end

-- UI primitives
local function section(parent, txt, icon, order, col)
    local f = mk("Frame", { Size = UDim2.new(1,0,0,28), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(f, 8); stroke(f, col or C.accent, 1, 0.4)
    local bar = mk("Frame", { Size = UDim2.new(0, 4, 0, 16), Position = UDim2.new(0, 10, 0.5, -8),
        BackgroundColor3 = col or C.accent, BorderSizePixel = 0, ZIndex = 4 }, f)
    round(bar, 2); gradTri(bar, col or C.accent, C.cyan, C.neon, 90)
    mk("TextLabel", { Size = UDim2.new(1, -30, 1, 0), Position = UDim2.new(0, 22, 0, 0),
        BackgroundTransparency = 1, Text = (icon and icon.."  " or "")..txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBlack, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, f)
end
local function toggle(parent, label, init, cb, order)
    local card = mk("Frame", { Size = UDim2.new(1,0,0,38), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-72,1,0), Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local trackF = mk("Frame", { Size = UDim2.new(0, 42, 0, 22), Position = UDim2.new(1,-52,0.5,-11),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(trackF, 11); local trSt = stroke(trackF, C.border2, 1, 0.4)
    local knob = mk("Frame", { Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, 3, 0.5, -8),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 5 }, trackF)
    round(knob, 8)
    local click = mk("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
        Text = "", Active = true, ZIndex = 6 }, card)
    local st = { Value = init or false }
    local function render()
        if st.Value then
            tween(trackF, TweenInfo.new(0.18), {BackgroundColor3 = C.green})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(1,-19,0.5,-8), BackgroundColor3 = Color3.new(1,1,1)})
            spcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.green}) end)
        else
            tween(trackF, TweenInfo.new(0.18), {BackgroundColor3 = C.bgDeep})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(0,3,0.5,-8), BackgroundColor3 = C.dim})
            spcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.border2}) end)
        end
    end
    st.Set = function(v, fire)
        st.Value = v and true or false; render()
        if fire ~= false then spcall(cb, st.Value) end
    end
    render(); click.MouseButton1Click:Connect(function() st.Set(not st.Value) end)
    return st
end
local function slider(parent, label, minv, maxv, def, cb, order, decimals)
    decimals = decimals or 0
    local card = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-90,0,14), Position = UDim2.new(0, 14, 0, 4),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local vlbl = mk("TextLabel", { Size = UDim2.new(0, 76, 0, 14), Position = UDim2.new(1,-90,0,4),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.cyan,
        Font = Enum.Font.GothamBlack, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 }, card)
    local trackF = mk("Frame", { Size = UDim2.new(1,-28,0,6), Position = UDim2.new(0, 14, 0, 30),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(trackF, 3); stroke(trackF, C.border, 1, 0.6)
    local fill = mk("Frame", { Size = UDim2.new(0,0,1,0), BackgroundColor3 = C.accent,
        BorderSizePixel = 0, ZIndex = 5 }, trackF)
    round(fill, 3); gradTri(fill, C.accent, C.neon, C.cyan, 0)
    local knob = mk("Frame", { Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(0,-7,0.5,-7),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 6 }, trackF)
    round(knob, 7); stroke(knob, C.accent, 1.5, 0)
    local db = mk("TextButton", { Size = UDim2.new(1,20,1,28), Position = UDim2.new(0,-10,0,-11),
        BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 7 }, trackF)
    local st = { Value = def }
    local function fmt(v)
        if decimals == 0 then return tostring(math.floor(v)) end
        return string.format("%."..decimals.."f", v)
    end
    local function setX(x, fire)
        local pct = math.clamp((x - trackF.AbsolutePosition.X) / math.max(trackF.AbsoluteSize.X, 1), 0, 1)
        local val = minv + (maxv - minv) * pct
        st.Value = val; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-7,0.5,-7)
        vlbl.Text = fmt(val); if fire ~= false then spcall(cb, val) end
    end
    local function setV(v, fire)
        v = math.clamp(v or def, minv, maxv)
        local pct = (v - minv) / (maxv - minv)
        st.Value = v; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-7,0.5,-7)
        vlbl.Text = fmt(v); if fire ~= false then spcall(cb, v) end
    end
    st.Set = setV; setV(def, false)
    local dg = false
    db.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = true; setX(i.Position.X) end
    end)
    UIS.InputChanged:Connect(function(i)
        if dg and i.UserInputType == Enum.UserInputType.MouseMovement then setX(i.Position.X) end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = false end
    end)
    return st
end
local function button(parent, label, color, cb, order, height)
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 36), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text, Font = Enum.Font.GothamBlack,
        TextSize = 12, AutoButtonColor = false, Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 8); stroke(b, color or C.border, 1, 0.3)
    if color then
        b.BackgroundColor3 = color; b.BackgroundTransparency = 0.85; b.TextColor3 = Color3.new(1,1,1)
        local g = mk("Frame", { Size = UDim2.new(1,0,1,0), BackgroundColor3 = color,
            BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 2 }, b)
        round(g, 8); grad(g, color, C.accent2, 0)
    end
    b.MouseEnter:Connect(function() spcall(function() tween(b, TweenInfo.new(0.15), {BackgroundTransparency = 0.7}) end) end)
    b.MouseLeave:Connect(function() spcall(function() tween(b, TweenInfo.new(0.15), {BackgroundTransparency = 0.85}) end) end)
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
local function badge(parent, text, color, order, height)
    local l = mk("TextLabel", { Size = UDim2.new(1,0,0,height or 24), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, Text = text, TextColor3 = color or C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(l, 7); stroke(l, color or C.cyan, 1, 0.5); pad(l, 4)
    return l
end

local nHost = mk("Frame", { Size = UDim2.new(0, 260, 0, 80), Position = UDim2.new(1, -280, 0, 70),
    BackgroundTransparency = 1, ZIndex = 20 }, gui)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) }, nHost)

local function notify(text, color)
    local c = mk("Frame", { Size = UDim2.new(1,0,0,32), Position = UDim2.new(1,300,0,0),
        BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 21 }, nHost)
    round(c, 8); stroke(c, color or C.accent, 1, 0.2)
    local bar = mk("Frame", { Size = UDim2.new(0, 3, 0, 22), Position = UDim2.new(0, 7, 0.5, -11),
        BackgroundColor3 = color or C.accent, BorderSizePixel = 0, ZIndex = 22 }, c)
    round(bar, 2); grad(bar, color or C.accent, C.cyan, 90)
    mk("TextLabel", { Size = UDim2.new(1,-22,1,0), Position = UDim2.new(0, 18, 0, 0),
        BackgroundTransparency = 1, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true, ZIndex = 22 }, c)
    tween(c, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Position = UDim2.new(0,0,0,0)})
    task.delay(3, function()
        if c and c.Parent then
            tween(c, TweenInfo.new(0.25), {Position = UDim2.new(1,300,0,0), BackgroundTransparency = 1})
            task.wait(0.25); if c then c:Destroy() end
        end
    end)
end

local logLbl, logLines = nil, {}
local function log(msg, color)
    table.insert(logLines, 1, {text = tostring(msg), color = color or C.text2})
    if #logLines > 30 then table.remove(logLines) end
    if logLbl then
        spcall(function()
            local arr = {}
            for i = 1, math.min(6, #logLines) do
                local l = logLines[i]
                table.insert(arr, ('<font color="#%s">%s</font>'):format(l.color:ToHex(), l.text))
            end
            logLbl.Text = table.concat(arr, "\n")
        end)
    end
    print("["..PRINT_PREFIX.."] "..tostring(msg))
end

-- ═══════════ FARM TAB (compact) ═══════════
local updSpawnBadge, rebuildLocationList, updateLocationTrigger
local doScan
local ord = 1

local statsRow = mk("Frame", { Size = UDim2.new(1,0,0,44), BackgroundTransparency = 1,
    LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center }, statsRow)

local function mkStatCell(label, color, wPct)
    local cell = mk("Frame", { Size = UDim2.new(wPct or 0.25, -4, 1, 0),
        BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 4 }, statsRow)
    round(cell, 8); stroke(cell, color or C.accent, 1, 0.4)
    local valLbl = mk("TextLabel", { Size = UDim2.new(1, -12, 0, 20), Position = UDim2.new(0, 6, 0, 4),
        BackgroundTransparency = 1, Text = "0", TextColor3 = color or C.accent,
        Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, cell)
    mk("TextLabel", { Size = UDim2.new(1, -12, 0, 12), Position = UDim2.new(0, 6, 0, 26),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.dim,
        Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, cell)
    return valLbl
end
local statItemsLbl = mkStatCell("ITEMS", C.cyan, 0.25)
local statNewLbl = mkStatCell("NEW", C.green, 0.25)
local statLocLbl = mkStatCell("LOCS", C.gold, 0.25)
local statHotLbl = mkStatCell("HOTSPOT", C.orange, 0.25)

local function updStatsRow()
    spcall(function()
        statItemsLbl.Text = tostring(#S.Items)
        local newCnt = 0; for _ in pairs(S.NewKeys) do newCnt = newCnt + 1 end
        statNewLbl.Text = tostring(newCnt)
        statLocLbl.Text = tostring(S.ScanStats.locations or 0)
        statHotLbl.Text = S.Hotspot.count > 0 and tostring(S.Hotspot.count) or "—"
    end)
end

section(tabFarm, "Scanner", "🔍", ord, C.neon); ord = ord + 1
button(tabFarm, "🔍 Scan all [F3]", C.accent, function()
    if S.ScanStats.lastScanProgress > 0 and S.ScanStats.lastScanProgress < S.ScanStats.lastScanTotal then
        notify("Scan already running", C.gold); return
    end
    showLoadOverlay()
    task.spawn(function()
        local n = scanAllProgressive(function(i, total, found) updateLoadProgress(i, total, found) end)
        hideLoadOverlay()
        if updItemList then updItemList() end
        if rebuildLocationList then rebuildLocationList() end
        if updateLocationTrigger then updateLocationTrigger() end
        if S.ItemESP.on then refreshItemESP() end
        updStatsRow()
        notify(("Found %d · %d locs"):format(n, S.ScanStats.locations), n > 0 and C.green or C.gold)
    end)
end, ord); ord = ord + 1

button(tabFarm, "🎯 ESP items (Highlight + Billboard)", C.cyan, function()
    if S.ItemESP.on then stopItemESP() else startItemESP() end
    saveCfg()
end, ord); ord = ord + 1

-- ═══════════ THROW TAB ═══════════
local tOrd = 1
section(tabThrow, "Throw Power", "🤾", tOrd, C.orange); tOrd = tOrd + 1
slider(tabThrow, "Power (0-100%)", 0, 100, S.Throw.power, function(v) S.Throw.power = math.floor(v); saveCfg() end, tOrd); tOrd = tOrd + 1
slider(tabThrow, "Up bias (0-100%)", 0, 100, S.Throw.upBias, function(v) S.Throw.upBias = math.floor(v); saveCfg() end, tOrd); tOrd = tOrd + 1
toggle(tabThrow, "Auto-throw after grab", S.Throw.auto, function(on) S.Throw.auto = on; saveCfg() end, tOrd); tOrd = tOrd + 1

section(tabThrow, "ThrowBoost (game)", "💥", tOrd, C.red); tOrd = tOrd + 1
toggle(tabThrow, "ThrowBoost — auto-boost Tools leaving hands", S.Cheats.ThrowBoost.on, function(on)
    S.Cheats.ThrowBoost.on = on; saveCfg()
    if on then startThrowBoost(); log("ThrowBoost ON ×"..S.Cheats.ThrowBoost.mult, C.green)
    else stopThrowBoost(); log("ThrowBoost OFF", C.gold) end
end, tOrd); tOrd = tOrd + 1

slider(tabThrow, "Boost multiplier (1-20x)", 1, 20, S.Cheats.ThrowBoost.mult, function(v)
    S.Cheats.ThrowBoost.mult = math.floor(v); saveCfg()
end, tOrd, 0); tOrd = tOrd + 1

slider(tabThrow, "Min speed to boost (studs/s)", 1, 100, S.Cheats.ThrowBoost.minSpeed, function(v)
    S.Cheats.ThrowBoost.minSpeed = math.floor(v); saveCfg()
end, tOrd); tOrd = tOrd + 1

slider(tabThrow, "Max speed cap (studs/s)", 100, 2000, S.Cheats.ThrowBoost.maxSpeed, function(v)
    S.Cheats.ThrowBoost.maxSpeed = math.floor(v); saveCfg()
end, tOrd); tOrd = tOrd + 1

button(tabThrow, "💥 Boost existing parts now", C.red, function()
    local n = boostExistingParts()
    notify(("Boosted: %d parts"):format(n), C.red)
    log(("boost existing: %d parts"):format(n), C.red)
end, tOrd); tOrd = tOrd + 1

section(tabThrow, "How ThrowBoost works", "ℹ", tOrd, C.cyan); tOrd = tOrd + 1
badge(tabThrow, "1) Enable ThrowBoost", C.dim, tOrd, 20); tOrd = tOrd + 1
badge(tabThrow, "2) When you throw a Tool → velocity ×multiplier", C.dim, tOrd, 20); tOrd = tOrd + 1
badge(tabThrow, "3) New parts with velocity > minSpeed → boost", C.dim, tOrd, 20); tOrd = tOrd + 1
badge(tabThrow, "4) Boost existing — boost all current parts once", C.dim, tOrd, 20); tOrd = tOrd + 1
badge(tabThrow, "Works for: Grenade, Ball, Throwable, Projectile", C.dim, tOrd, 20); tOrd = tOrd + 1

-- ═══════════ CHEATS TAB (NEW) ═══════════
local chOrd = 1

section(tabCheats, "Hook Status", "🔌", chOrd, C.green); chOrd = chOrd + 1
local hookStatusBadge = badge(tabCheats, "Hook: not installed", C.dim, chOrd, 24); chOrd = chOrd + 1

local function updateHookStatus()
    spcall(function()
        if S.Cheats.hookInstalled then
            hookStatusBadge.Text = "✅ Hook: " .. S.Cheats.hookMethod .. " active"
            hookStatusBadge.TextColor3 = C.green
        elseif S.Cheats.hookMethod:sub(1, 4) == "hook" then
            hookStatusBadge.Text = "⚠ " .. S.Cheats.hookMethod
            hookStatusBadge.TextColor3 = C.orange
        elseif S.Cheats.hookMethod == "unavailable" then
            hookStatusBadge.Text = "⚠ hookmetamethod unavailable in this executor"
            hookStatusBadge.TextColor3 = C.red
        else
            hookStatusBadge.Text = "Hook: not installed — install to use Damage/Money"
            hookStatusBadge.TextColor3 = C.dim
        end
    end)
end
updateHookStatus()

button(tabCheats, "🔌 Install namecall hook", C.green, function()
    local okH, errH = installNamecallHook()
    updateHookStatus()
    if okH then notify("Hook installed", C.green); log("namecall hook installed", C.green)
    else notify("Hook fail: "..tostring(errH or S.Cheats.hookMethod), C.red); log("hook fail: "..tostring(errH), C.red) end
end, chOrd); chOrd = chOrd + 1

section(tabCheats, "Damage Multiplier", "⚔", chOrd, C.red); chOrd = chOrd + 1
toggle(tabCheats, "Enable Damage multiplier (hook required)", S.Cheats.DamageMult.on, function(on)
    S.Cheats.DamageMult.on = on; saveCfg()
    if on and not S.Cheats.hookInstalled then
        installNamecallHook(); updateHookStatus()
    end
    log(on and ("DamageMult ON ×"..S.Cheats.DamageMult.val) or "DamageMult OFF", on and C.green or C.gold)
end, chOrd); chOrd = chOrd + 1

slider(tabCheats, "Damage ×multiplier (1-100)", 1, 100, S.Cheats.DamageMult.val, function(v)
    S.Cheats.DamageMult.val = math.floor(v); saveCfg()
end, chOrd); chOrd = chOrd + 1

toggle(tabCheats, "⚡ INSTANT KILL (TakeDamage → 999999)", S.Cheats.InstantKill, function(on)
    S.Cheats.InstantKill = on; saveCfg()
    if on and not S.Cheats.hookInstalled then
        installNamecallHook(); updateHookStatus()
    end
    log(on and "InstantKill ON" or "InstantKill OFF", on and C.red or C.gold)
end, chOrd); chOrd = chOrd + 1

section(tabCheats, "Attack Speed", "⚡", chOrd, C.orange); chOrd = chOrd + 1
toggle(tabCheats, "Enable AttackSpeed (spams Tool:Activate)", S.Cheats.AttackSpeed.on, function(on)
    S.Cheats.AttackSpeed.on = on; saveCfg()
    if on then startAttackSpeed(); log("AttackSpeed ON ×"..S.Cheats.AttackSpeed.val, C.green)
    else stopAttackSpeed(); log("AttackSpeed OFF", C.gold) end
end, chOrd); chOrd = chOrd + 1

slider(tabCheats, "Attack speed (1-10x)", 1, 10, S.Cheats.AttackSpeed.val, function(v)
    S.Cheats.AttackSpeed.val = math.floor(v); saveCfg()
    if S.Cheats.AttackSpeed.on then startAttackSpeed() end
end, chOrd); chOrd = chOrd + 1

toggle(tabCheats, "Auto-fire (spam activate regardless)", S.Cheats.AutoFire.on, function(on)
    S.Cheats.AutoFire.on = on; saveCfg()
    if on then startAutoFire(); log("AutoFire ON", C.green)
    else stopAutoFire(); log("AutoFire OFF", C.gold) end
end, chOrd); chOrd = chOrd + 1

slider(tabCheats, "Auto-fire interval (0.02-1s)", 0.02, 1, S.Cheats.AutoFire.interval, function(v)
    S.Cheats.AutoFire.interval = v; saveCfg()
    if S.Cheats.AutoFire.on then startAutoFire() end
end, chOrd, 2); chOrd = chOrd + 1

toggle(tabCheats, "No cooldown (zero out cooldown values)", S.Cheats.NoCooldown.on, function(on)
    S.Cheats.NoCooldown.on = on; saveCfg()
    log(on and "NoCooldown ON" or "NoCooldown OFF", on and C.green or C.gold)
end, chOrd); chOrd = chOrd + 1

section(tabCheats, "Money Multiplier", "💰", chOrd, C.gold); chOrd = chOrd + 1
toggle(tabCheats, "Enable Money multiplier (hook + leaderstats)", S.Cheats.MoneyMult.on, function(on)
    S.Cheats.MoneyMult.on = on; saveCfg()
    if on then
        if not S.Cheats.hookInstalled then installNamecallHook(); updateHookStatus() end
        startMoneyMult(); log("MoneyMult ON ×"..S.Cheats.MoneyMult.val, C.green)
    else
        stopMoneyMult(); log("MoneyMult OFF", C.gold)
    end
end, chOrd); chOrd = chOrd + 1

slider(tabCheats, "Money ×multiplier (1-100)", 1, 100, S.Cheats.MoneyMult.val, function(v)
    S.Cheats.MoneyMult.val = math.floor(v); saveCfg()
end, chOrd); chOrd = chOrd + 1

section(tabCheats, "Info", "ℹ", chOrd, C.cyan); chOrd = chOrd + 1
badge(tabCheats, "Damage/Money: require hook + client-side trust", C.dim, chOrd, 22); chOrd = chOrd + 1
badge(tabCheats, "AttackSpeed: works via spamming Activate", C.dim, chOrd, 22); chOrd = chOrd + 1
badge(tabCheats, "Money: tries leaderstats + FireServer args", C.dim, chOrd, 22); chOrd = chOrd + 1
badge(tabCheats, "All cheats client-side → may not work on secured games", C.dim, chOrd, 22); chOrd = chOrd + 1

-- ═══════════ QUICK TAB ═══════════
local qOrd = 1
section(tabQuick, "Quick Actions", "⚡", qOrd, C.gold); qOrd = qOrd + 1

button(tabQuick, "🔥 TP to TOP priority item", C.green, function()
    local best, bestP = nil, -math.huge
    for _, it in ipairs(S.Items) do
        if not S.Progress[it.key] and not S.DeadKeys[it.key] and (it.priority or 0) > bestP then
            best = it; bestP = it.priority or 0
        end
    end
    if best then
        task.spawn(function()
            sound(SFX.tp)
            if tpTo(best.pos + Vector3.new(0, 2, 0)) then
                log(("🔥 TP → %s (p%d)"):format(best.name, bestP), C.green)
            end
        end)
    else notify("No untaken items", C.gold) end
end, qOrd); qOrd = qOrd + 1

button(tabQuick, "🍎 Collect ALL fruits (auto)", C.gold, function()
    task.spawn(function()
        local cnt = 0
        for _, it in ipairs(S.Items) do
            if it.kind == "fruit" and not S.Progress[it.key] and not S.DeadKeys[it.key]
                and it.obj and it.obj.Parent then
                local okG = stealOne(it, holdBarFrame, holdBarFill)
                if okG then cnt = cnt + 1 end
                task.wait(0.15)
            end
        end
        notify(("Fruits collected: %d"):format(cnt), cnt > 0 and C.green or C.gold)
    end)
end, qOrd); qOrd = qOrd + 1

button(tabQuick, "🔘 Collect ALL prompts (auto)", C.cyan, function()
    task.spawn(function()
        local cnt = 0
        for _, it in ipairs(S.Items) do
            if it.kind == "prompt" and not S.Progress[it.key] and not S.DeadKeys[it.key]
                and it.obj and it.obj.Parent then
                local okG = stealOne(it, holdBarFrame, holdBarFill)
                if okG then cnt = cnt + 1 end
                task.wait(0.15)
            end
        end
        notify(("Prompts: %d"):format(cnt), cnt > 0 and C.green or C.gold)
    end)
end, qOrd); qOrd = qOrd + 1

-- ═══════════ ADMIN TAB (compact) ═══════════
local admOrd = 1

section(tabAdmin, "Movement", "⚡", admOrd, C.gold); admOrd = admOrd + 1
local speedSlider, jumpSlider
toggle(tabAdmin, "Speedhack", S.Speed.on, function(on)
    setSpeed(on, (speedSlider and speedSlider.Value) or S.Speed.val); saveCfg()
end, admOrd); admOrd = admOrd + 1
speedSlider = slider(tabAdmin, "WalkSpeed", 16, 1000, S.Speed.val, function(v)
    S.Speed.val = math.floor(v); if S.Speed.on then setSpeed(true, S.Speed.val) end; saveCfg()
end, admOrd); admOrd = admOrd + 1

toggle(tabAdmin, "Jumphack", S.Jump.on, function(on)
    setJump(on, (jumpSlider and jumpSlider.Value) or S.Jump.val); saveCfg()
end, admOrd); admOrd = admOrd + 1
jumpSlider = slider(tabAdmin, "JumpPower", 50, 1000, S.Jump.val, function(v)
    S.Jump.val = math.floor(v); if S.Jump.on then setJump(true, S.Jump.val) end; saveCfg()
end, admOrd); admOrd = admOrd + 1

toggle(tabAdmin, "Fly mode [F6]", S.Fly.on, function(on)
    S.Fly.on = on; saveCfg(); if on then startFly() else stopFly() end
end, admOrd); admOrd = admOrd + 1
slider(tabAdmin, "Fly speed", 10, 500, S.Fly.speed, function(v) S.Fly.speed = math.floor(v); saveCfg() end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Health", "❤", admOrd, C.red); admOrd = admOrd + 1
toggle(tabAdmin, "Godmode", S.God, function(on)
    S.God = on; saveCfg(); if on then startGod() else stopGod() end
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Stealth", "👻", admOrd, C.cyan); admOrd = admOrd + 1
toggle(tabAdmin, "Noclip [F2]", S.Noclip.on, function(on)
    if on then startNoclip() else stopNoclip() end
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Invisible [F7]", S.Invisible.on, function(on)
    if on then startInvisible() else stopInvisible() end
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Anti-Void", S.AntiVoid.on, function(on)
    if on then startAntiVoid() else stopAntiVoid() end
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Anti-Ragdoll", S.AntiRagdoll.on, function(on)
    if on then startAntiRagdoll() else stopAntiRagdoll() end
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Lighting", "💡", admOrd, C.gold); admOrd = admOrd + 1
toggle(tabAdmin, "Fullbright [F10]", S.Fullbright.on, function(on)
    if on then startFullbright() else stopFullbright() end
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Camera", "🎥", admOrd, C.accent); admOrd = admOrd + 1
toggle(tabAdmin, "Freecam [F11]", S.Freecam.on, function(on)
    if on then startFreecam() else stopFreecam() end
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Click TP", S.ClickTP.on, function(on)
    if on then startClickTP() else stopClickTP() end
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Players", "👥", admOrd, C.neon); admOrd = admOrd + 1
toggle(tabAdmin, "ESP Players [F8]", S.ESPPlayers.on, function(on)
    if on then startPlayerESP() else stopPlayerESP() end
end, admOrd); admOrd = admOrd + 1
button(tabAdmin, "🔄 Fling nearby players", C.orange, function()
    local n = flingPlayers()
    log(("fling %d"):format(n), n > 0 and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Character", "🧍", admOrd, C.green); admOrd = admOrd + 1
slider(tabAdmin, "Character size", 0.5, 5, S.CharScale.val, function(v)
    S.CharScale.val = v; if S.CharScale.on then applyCharScale() end
end, admOrd, 2); admOrd = admOrd + 1
toggle(tabAdmin, "Active Scale", S.CharScale.on, function(on)
    if on then startCharScale() else stopCharScale() end
end, admOrd); admOrd = admOrd + 1

button(tabAdmin, "🧹 Reset ALL", C.red, function()
    S.Progress = {}; S.SuccessByKind = {}; S.FailCount = {}; S.DeadKeys = {}
    saveProg(); notify("Full reset", C.red)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Hotkeys", "⌨", admOrd, C.dim); admOrd = admOrd + 1
badge(tabAdmin, "F2 Noclip · F6 Fly · F7 Invis · F8 ESP · F10 FB · F11 Freecam", C.dim, admOrd, 22); admOrd = admOrd + 1
badge(tabAdmin, "F1 Min · F3 Scan · F4 Farm · F5 Throw · F9 Quick · L Spawn", C.dim, admOrd, 22); admOrd = admOrd + 1

-- ═══════════ HOTKEYS ═══════════
track("hotkeys", UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.F1 then spcall(function() setMinimized(not S.Minimized) end) end
    if i.KeyCode == Enum.KeyCode.F2 then spcall(function()
        if S.Noclip.on then stopNoclip() else startNoclip() end
    end) end
    if i.KeyCode == Enum.KeyCode.F3 then spcall(function()
        if S.ActiveTab == "farm" then
            -- trigger scan
            task.spawn(function()
                if S.ScanStats.lastScanProgress > 0 and S.ScanStats.lastScanProgress < S.ScanStats.lastScanTotal then return end
                showLoadOverlay()
                local n = scanAllProgressive(function(i, total, found) updateLoadProgress(i, total, found) end)
                hideLoadOverlay()
                if updItemList then updItemList() end
                if rebuildLocationList then rebuildLocationList() end
                if updateLocationTrigger then updateLocationTrigger() end
                if S.ItemESP.on then refreshItemESP() end
                updStatsRow()
                notify(("Found %d"):format(n), C.green)
            end)
        end
    end) end
    if i.KeyCode == Enum.KeyCode.F4 then spcall(function() switchTab("farm") end) end
    if i.KeyCode == Enum.KeyCode.F5 then spcall(function() switchTab("throw") end) end
    if i.KeyCode == Enum.KeyCode.F6 then spcall(function()
        S.Fly.on = not S.Fly.on; saveCfg()
        if S.Fly.on then startFly() else stopFly() end
    end) end
    if i.KeyCode == Enum.KeyCode.F7 then spcall(function()
        if S.Invisible.on then stopInvisible() else startInvisible() end
    end) end
    if i.KeyCode == Enum.KeyCode.F8 then spcall(function()
        if S.ESPPlayers.on then stopPlayerESP() else startPlayerESP() end
    end) end
    if i.KeyCode == Enum.KeyCode.F9 then spcall(function() switchTab("quick") end) end
    if i.KeyCode == Enum.KeyCode.F10 then spcall(function()
        if S.Fullbright.on then stopFullbright() else startFullbright() end
    end) end
    if i.KeyCode == Enum.KeyCode.F11 then spcall(function()
        if S.Freecam.on then stopFreecam() else startFreecam() end
    end) end
    if i.KeyCode == Enum.KeyCode.L then spcall(function()
        if not S.SpawnPos then autoSpawn() end
        if not S.SpawnPos then notify("Spawn not set", C.gold); return end
        if forceTPSpawn(false, false, "L-key") then log("⌨ L → spawn", C.cyan) end
    end) end
    if i.KeyCode == Enum.KeyCode.Escape then
        spcall(closeLocationDropdown); spcall(closeSortDropdown)
    end
end))

-- ═══════════ BOOT RESTORE ═══════════
task.delay(0.3, function()
    if not S.SpawnPos then
        if autoSpawn(true) then spcall(updSpawnBadge); log("📍 Spawn auto-detected", C.green) end
    end
    if S.Speed.on then setSpeed(true, S.Speed.val) end
    if S.Jump.on then setJump(true, S.Jump.val) end
    if S.Fly.on then startFly() end
    if S.God then startGod() end
    if S.ItemESP.on then startItemESP() end
    if S.Cheats.ThrowBoost.on then startThrowBoost() end
    if S.Cheats.DamageMult.on or S.Cheats.MoneyMult.on or S.Cheats.InstantKill then
        installNamecallHook(); updateHookStatus()
    end
    if S.Cheats.AttackSpeed.on then startAttackSpeed() end
    if S.Cheats.AutoFire.on then startAutoFire() end
    if S.Cheats.MoneyMult.on then startMoneyMult() end
    if S.Cheats.NoCooldown.on then applyNoCooldown() end
    if updateLocationTrigger then updateLocationTrigger() end
    if updStatsRow then updStatsRow() end
end)

-- No cooldown loop (applies periodically)
task.spawn(function()
    while true do
        task.wait(0.5)
        if not gui or not gui.Parent then break end
        if S.Cheats.NoCooldown.on then
            spcall(applyNoCooldown)
        end
    end
end)

-- ═══════════ OPEN ANIMATION ═══════════
win.Size = UDim2.new(0, 0, 0, 0)
tween(win, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    {Size = UDim2.new(0, WIN_W, 0, WIN_H)})

log("Kaisar v54.5 ready — Cheats tab + ThrowBoost", C.cyan)
log(("executor: %s · hookmetamethod: %s"):format(
    executorName(), tostring(API.hookmetamethod)), C.dim)
log("Damage×, InstantKill, AttackSpeed, AutoFire, NoCooldown, Money×, ThrowBoost", C.green)
log("F4 Farm · F5 Throw · F9 Quick", C.gold)

end)

if not ok then
    warn("["..PRINT_PREFIX.."] v54.5 boot err: "..tostring(err))
end
