-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Lite v59.1 — full (bugfix over v59.0 + Q-TP spawn + redesigned UI)
-- CHANGELOG over v59.0:
--   #1 _d() XOR-декодер: добавлен fallback на Luau bitwise оператор ~
--      (если bit32 отсутствует/урезан в песочнице — раньше был "attempt to call nil value")
--   #2 RE-INJECT GUARD: включён ключ __KAISAR_V590 + типовая проверка методов
--      (раньше повторный запуск не чистил v59.0)
--   #3 Удалён continue в grabAndVerify (часть сборок Luau его не парсит → loadstring = nil)
--   #4 Удалены continue в autoFarmLoop (три места, та же причина)
--   #5 installOneShotHook: pcall вокруг hookmetamethod, pcall вокруг getnamecallmethod,
--      проверка type(hooked) == "function" перед вызовом оригинала
--   #6 _G.__KAISAR_V590 инициализация защищена от двойного запуска
-- Q-TP на спавн (клавиша Q) и переработанный UI сохранены из v59.0

-- ═══════════ RE-INJECT GUARD ═══════════
for _, key in ipairs({
    "__KAISAR_V590", "__KAISAR_V583", "__KAISAR_V582",
    "__KAISAR_V581", "__KAISAR_V580", "__KAISAR_V570",
}) do
    local prev = _G[key]
    if type(prev) == "table" then
        if type(prev._cleanup) == "function" then pcall(prev._cleanup) end
        if type(prev._conns) == "table" then
            for _, c in pairs(prev._conns) do
                if c and c.Disconnect then pcall(function() c:Disconnect() end) end
            end
        end
        if prev._gui and prev._gui.Destroy then
            pcall(function() prev._gui:Destroy() end)
        end
        if prev._afkThread then pcall(function() task.cancel(prev._afkThread) end) end
        if prev._autoFarmThread then pcall(function() task.cancel(prev._autoFarmThread) end) end
        if prev._scanThread then pcall(function() task.cancel(prev._scanThread) end) end
        if prev._charWatchdog then pcall(function() task.cancel(prev._charWatchdog) end) end
        prev._charWatchdogRun = false
        if _G.__KAISAR_ONESHOT_HOOK_INSTALLED then
            _G.__KAISAR_ONESHOT_ACTIVE = false
        end
    end
end

-- ═══════════ SERVICES ═══════════
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = workspace
local LP = Players.LocalPlayer

-- ═══════════ STRING OBFUSCATION ═══════════
local function _d(s, k)
    k = k or 0x5A
    local t = {}
    -- FIX #1: bit32 может отсутствовать или быть урезан в песочнице экзекутора
    local hasBit32 = false
    if type(bit32) == "table" and type(bit32.bxor) == "function" then
        hasBit32 = true
    end
    for i = 1, #s do
        local b = string.byte(s, i)
        local x
        if hasBit32 then
            x = bit32.bxor(b, k)
        else
            x = b ~ k
        end
        t[i] = string.char(x)
    end
    return table.concat(t)
end
local GUI_NAME = _d("\17\59\51\41\59\40\22\51\46\63")
local PRINT_PREFIX = _d("\17\59\51\41\59\40")
local BV_NAME = _d("\28\54\35\24\53\62\35\12\63\54\53\57\51\46\35")
local BG_NAME = _d("\28\54\35\24\53\62\35\29\35\40\53")

-- ═══════════ JITTER / SP-CALL ═══════════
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
    ScanRunning = false, ScanComplete = false, ScanAbort = false, ScanThread = nil,
    Speed={on=false, val=100}, Jump={on=false, val=300},
    God=false, OneShot={on=false}, AFK=true, afkThread=nil,
    Fly={on=false, speed=50},
    Noclip={on=false, saved=setmetatable({}, {__mode="k"})},
    Invisible={on=false, saved=setmetatable({}, {__mode="k"})},
    Fullbright={on=false, saved=nil},
    ESPPlayers={on=false, highlights={}, drawings={}},
    ItemESP={on=false, highlights={}, billboards={}, drawings={}},
    Freecam={on=false, savedType=nil, savedCF=nil, pos=nil, rot=nil},
    AntiVoid={on=false}, ClickTP={on=false}, Spectate={on=false, target=nil},
    AntiRagdoll={on=false}, CharScale={on=false, val=1},
    DeepScan=false, SpawnPos=nil,
    TPMode="instant",
    Items={}, ScanRange=5e8,
    ListQuery="", ListFilter="all", ListSort="dist_asc", ListLocation="all",
    Total=0, SessionTaken=0, TPCount=0, Progress={},
    Det={PromptCooldown=0.05, lastPrompt=0},
    ScanStats={objects=0, found=0, time=0, tpAttempt=0, tpSuccess=0, tpFail=0,
        grabAttempt=0, grabDestroyed=0, grabHeld=0, grabHoldDuration=0,
        tpBackCount=0, lastScanProgress=0, lastScanTotal=0, lastScanFound=0,
        byKind={fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0, npc=0, location=0},
        locations=0},
    Prof={scanMs=0, tpMs=0, grabMs=0, tpCount=0, grabCount=0, lastScanAt=0},
    _conns={}, _lastEventText="",
    Minimized=false, CompactUI=false, ActiveTab="farm",
    WinX=0, WinY=0, WinXSaved=false, WinYSaved=false,
    Debug=false,
    AutoFarm={on=false, mode="all", delay=0.15, thread=nil, failed={}},
    _itemRows = {},
    Hotkeys={QTPSpawn=true, QTPSpawnCooldown=0.5, lastQTP=0},
}

-- FIX #6: страховка от двойного запуска перед перезаписью
if _G.__KAISAR_V590 then
    pcall(function() _G.__KAISAR_V590._charWatchdogRun = false end)
    if type(_G.__KAISAR_V590._charWatchdog) == "number" then
        pcall(function() task.cancel(_G.__KAISAR_V590._charWatchdog) end)
    end
end
_G.__KAISAR_V590 = {
    _conns = S._conns, _gui = nil, _afkThread = nil, _autoFarmThread = nil,
    _scanThread = nil, _cleanup = nil, _charWatchdog = nil, _charWatchdogRun = true,
}

-- ═══════════ CONN REGISTRY ═══════════
local function track(name, conn)
    if S._conns[name] then pcall(function() S._conns[name]:Disconnect() end) end
    S._conns[name] = conn; return conn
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

-- ═══════════ PLAYER GUI ═══════════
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
    HttpGet = type(game.HttpGet) == "function",
    loadstring = type(loadstring) == "function",
    hookmetamethod = type(hookmetamethod) == "function",
    getnamecallmethod = type(getnamecallmethod) == "function",
    Drawing = (type(Drawing) == "table" and type(Drawing.new) == "function"),
}

-- ═══════════ COLORS ═══════════
local C = {
    bg=Color3.fromRGB(11,13,18), bgDeep=Color3.fromRGB(6,7,10), card=Color3.fromRGB(20,24,32),
    card2=Color3.fromRGB(28,34,46), hover=Color3.fromRGB(40,50,66),
    accent=Color3.fromRGB(99,102,241), accent2=Color3.fromRGB(79,70,229), neon=Color3.fromRGB(129,140,248),
    cyan=Color3.fromRGB(56,189,248), green=Color3.fromRGB(34,197,94), red=Color3.fromRGB(239,68,68),
    gold=Color3.fromRGB(250,204,21), orange=Color3.fromRGB(249,115,22),
    text=Color3.fromRGB(241,245,249), text2=Color3.fromRGB(148,163,184),
    dim=Color3.fromRGB(71,85,105), border=Color3.fromRGB(38,46,62), border2=Color3.fromRGB(52,64,84),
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
local function grad(o, c1, c2, rot)
    local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(c1, c2); g.Rotation = rot or 90; g.Parent = o; return g
end
local function gradTri(o, c1, c2, c3, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(0.5, c2), ColorSequenceKeypoint.new(1, c3),
    })
    g.Rotation = rot or 90; g.Parent = o; return g
end
local function tween(o, ti, props)
    local t = TweenSvc:Create(o, ti, props); t:Play(); return t
end
local function fmtDist(d)
    if d >= 1000 then return ("%.1fкм"):format(d/1000) end
    return ("%.0fм"):format(d)
end

-- ═══════════ CHAR HELPERS ═══════════
local function getHum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getBP() return LP:FindFirstChildOfClass("Backpack") end
local function isAlive()
    local h = getHum(); return h and h.Health > 0
end
local function objPos(o)
    local ok2, p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        return pp and pp.Position
    end)
    return ok2 and p or nil
end

-- ═══════════ SOUND ═══════════
local _soundPool = {}
local function sound(id)
    pcall(function()
        local key = tostring(id)
        local s = _soundPool[key]
        if s and s.Parent then s.TimePosition = 0; s:Play(); return end
        local s2 = Instance.new("Sound"); s2.SoundId = "rbxassetid://"..id
        s2.Volume = 0.22; s2.Parent = SoundSvc; s2:Play()
        _soundPool[key] = s2
    end)
end
local SFX = { ok=12221967, fail=4612375236, tp=6895079853, spawn=9118823103 }

-- ═══════════ CONFIG ═══════════
local CFG = "kaisar_v590.json"
local PROG = "kaisar_v590_progress.json"

local function sw(p, d) if API.writefile then pcall(function() writefile(p, d) end) end end
local function sr(p)
    if not API.readfile then return nil end
    local ok2, d; pcall(function() d = readfile(p) end)
    return d
end
local function cfgSer()
    return HttpSvc:JSONEncode({
        Speed={on=S.Speed.on, val=S.Speed.val}, Jump={on=S.Jump.on, val=S.Jump.val},
        God=S.God, OneShot=S.OneShot.on, AFK=S.AFK, Fly={on=S.Fly.on, speed=S.Fly.speed},
        ScanRange=S.ScanRange, DeepScan=S.DeepScan, ItemESP=S.ItemESP.on, ESPPlayers=S.ESPPlayers.on,
        Noclip=S.Noclip.on, Invisible=S.Invisible.on, Fullbright=S.Fullbright.on,
        ClickTP=S.ClickTP.on, AntiVoid=S.AntiVoid.on, AntiRagdoll=S.AntiRagdoll.on,
        CharScale={on=S.CharScale.on, val=S.CharScale.val},
        SpawnPos=S.SpawnPos and {X=S.SpawnPos.X, Y=S.SpawnPos.Y, Z=S.SpawnPos.Z} or nil,
        CompactUI=S.CompactUI, Debug=S.Debug, Minimized=S.Minimized, ActiveTab=S.ActiveTab,
        TPMode=S.TPMode,
        WinX=S.WinXSaved and S.WinX or nil, WinY=S.WinYSaved and S.WinY or nil,
        ListFilter=S.ListFilter, ListSort=S.ListSort, ListLocation=S.ListLocation,
        AutoFarm={on=S.AutoFarm.on, mode=S.AutoFarm.mode, delay=S.AutoFarm.delay},
        Hotkeys={QTPSpawn=S.Hotkeys.QTPSpawn, QTPSpawnCooldown=S.Hotkeys.QTPSpawnCooldown},
    })
end
local function cfgApply(c)
    if type(c) ~= "table" then return end
    if type(c.Speed)=="table" then S.Speed.on=c.Speed.on==true; S.Speed.val=tonumber(c.Speed.val) or S.Speed.val end
    if type(c.Jump)=="table" then S.Jump.on=c.Jump.on==true; S.Jump.val=tonumber(c.Jump.val) or S.Jump.val end
    if type(c.Fly)=="table" then S.Fly.on=c.Fly.on==true; S.Fly.speed=tonumber(c.Fly.speed) or S.Fly.speed end
    S.God = c.God == true
    S.OneShot.on = c.OneShot == true
    S.AFK = c.AFK ~= false
    S.Debug = c.Debug == true
    S.DeepScan = c.DeepScan == true
    S.ItemESP.on = c.ItemESP == true
    S.ESPPlayers.on = c.ESPPlayers == true
    S.Noclip.on = c.Noclip == true
    S.Invisible.on = c.Invisible == true
    S.Fullbright.on = c.Fullbright == true
    S.ClickTP.on = c.ClickTP == true
    S.AntiVoid.on = c.AntiVoid == true
    S.AntiRagdoll.on = c.AntiRagdoll == true
    if type(c.CharScale) == "table" then
        S.CharScale.on = c.CharScale.on == true
        S.CharScale.val = tonumber(c.CharScale.val) or S.CharScale.val
    end
    local sr2 = tonumber(c.ScanRange); if not sr2 or sr2 < 1000 then sr2 = 5e8 end
    S.ScanRange = sr2
    if c.SpawnPos then pcall(function() S.SpawnPos = Vector3.new(c.SpawnPos.X, c.SpawnPos.Y, c.SpawnPos.Z) end) end
    S.CompactUI = c.CompactUI == true
    S.Minimized = c.Minimized == true
    if c.ActiveTab and c.ActiveTab ~= "" then S.ActiveTab = c.ActiveTab end
    if c.TPMode == "instant" or c.TPMode == "run" or c.TPMode == "fly" then S.TPMode = c.TPMode end
    if type(c.WinX) == "number" and type(c.WinY) == "number" then
        S.WinX = c.WinX; S.WinY = c.WinY; S.WinXSaved = true; S.WinYSaved = true
    end
    if c.ListFilter and c.ListFilter ~= "" then S.ListFilter = c.ListFilter end
    if c.ListSort and c.ListSort ~= "" then S.ListSort = c.ListSort end
    if c.ListLocation and c.ListLocation ~= "" then S.ListLocation = c.ListLocation end
    if type(c.AutoFarm) == "table" then
        S.AutoFarm.on = c.AutoFarm.on == true
        S.AutoFarm.mode = c.AutoFarm.mode or "all"
        S.AutoFarm.delay = tonumber(c.AutoFarm.delay) or 0.15
    end
    if type(c.Hotkeys) == "table" then
        S.Hotkeys.QTPSpawn = c.Hotkeys.QTPSpawn ~= false
        S.Hotkeys.QTPSpawnCooldown = tonumber(c.Hotkeys.QTPSpawnCooldown) or 0.5
    end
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
local function clearProg()
    S.Progress = {}; saveProg()
end
loadCfg(); loadProg()
if S.ScanRange < 1000 then S.ScanRange = 5e8 end

-- ═══════════ KIND DETECT ═══════════
local KIND_INFO = {
    fruit={icon="🍎", color=Color3.fromRGB(251,191,36), name="Фрукты"},
    egg={icon="🥚", color=Color3.fromRGB(253,224,71), name="Яйца"},
    prompt={icon="🔘", color=Color3.fromRGB(56,189,248), name="Промпты"},
    click={icon="👆", color=Color3.fromRGB(125,211,252), name="Клики"},
    tool={icon="🛠", color=Color3.fromRGB(52,211,153), name="Инструменты"},
    touch={icon="👋", color=Color3.fromRGB(251,146,60), name="Касания"},
    npc={icon="👤", color=Color3.fromRGB(248,113,113), name="НПС"},
    location={icon="📍", color=Color3.fromRGB(14,165,233), name="Локации"},
}
local PICKABLE_KINDS = {fruit=true, egg=true, prompt=true, click=true, tool=true, touch=true}
local KIND_ORDER = {"all", "fruit", "egg", "prompt", "click", "tool", "touch", "npc", "location"}
local LIST_FILTER_ORDER = {"all", "not_taken", "taken", "fruit", "egg", "prompt", "click", "tool", "touch", "npc", "location"}
local LIST_SORT_ORDER = {"dist_asc", "dist_desc", "name_asc", "name_desc", "kind", "loc"}

local KEYWORDS = {
    collectibles = {"coin","gem","crystal","orb","pickup","collect","loot","token",
        "shard","fragment","star","cash","money","gold","silver","ring","pearl",
        "chest","drop","reward","item","xp","exp","soul","core","essence","rune",
        "badge","trophy","collectible","egg","seed","fruit"},
    weapons = {"sword","gun","knife","blade","rifle","pistol","shotgun","bow",
        "axe","hammer","weapon","dagger","spear","staff","wand","launcher",
        "cannon","musket","sniper","smg","ak","m4","glock","uzi","revolver",
        "crossbow","flamethrower","grenade","bomb","explosive","saber","katana"},
    health = {"health","medkit","heal","hp","potion","aid","bandage","regen",
        "medipack","firstaid","kit","life","cure","antidote","food","drink",
        "flask","elixir","berry","mushroom","meat","bread"},
    locations = {"spawn","checkpoint","waypoint","gate","door","portal","region",
        "zone","area","base","flag","point","node","objective","marker",
        "platform","lobby","teleport","exit","entrance","hub","warp",
        "shop","npc","vendor","boss","arena","safe","vault","tower"},
}

local function matchKeywords(name, kws)
    if type(name) ~= "string" then return false end
    local low = string.lower(name)
    for _, kw in ipairs(kws) do
        if string.find(low, kw, 1, true) then return true end
    end
    return false
end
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

local kindCache = setmetatable({}, {__mode = "k"})
local KIND_CACHE_TTL = 2.0
local function detectKind(o)
    local cached = kindCache[o]
    if cached ~= nil then
        if cached.hit == false then
            if tick() - (cached.t or 0) < KIND_CACHE_TTL then return nil end
        elseif cached.exp and tick() < cached.exp then
            return cached[1], cached[2]
        end
    end
    local ok2, k, a = pcall(function()
        if o == WS then return nil end
        local myChar = LP.Character
        if myChar and o:IsDescendantOf(myChar) then return nil end
        local bp = getBP(); if bp and o:IsDescendantOf(bp) then return nil end
        if o:IsA("Tool") then
            if isFruitObject(o) then return "fruit", "Fruit tool" end
            return "tool", "Tool"
        end
        if (o:IsA("Model") or o:IsA("BasePart")) and isFruitObject(o) then
            return "fruit", "Fruit"
        end
        if isEggStr(o.Name) then return "egg", "egg name" end
        if S.DeepScan then
            if matchKeywords(o.Name, KEYWORDS.collectibles) then return "fruit", "collectible" end
            if matchKeywords(o.Name, KEYWORDS.weapons) then return "tool", "weapon" end
            if matchKeywords(o.Name, KEYWORDS.health) then return "touch", "health" end
        end
        if not (o:IsA("Model") or o:IsA("BasePart")) then return nil end
        local prompt = o:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt then
            if prompt.Enabled or S.DeepScan then return "prompt", (prompt.ActionText or "?") end
        end
        local click = o:FindFirstChildWhichIsA("ClickDetector", true)
        if click then
            if click.Enabled ~= false or S.DeepScan then return "click", "Click" end
        end
        if o:IsA("BasePart") then
            if o:FindFirstChildWhichIsA("TouchTransmitter", true) or o:FindFirstChildWhichIsA("TouchInterest", true) then
                return "touch", "Touch"
            end
        end
        if o:IsA("Model") and o:FindFirstChildOfClass("Humanoid") then
            local isPlayer = false
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr.Character == o then isPlayer = true; break end
            end
            if not isPlayer then return "npc", "NPC" end
        end
        if S.DeepScan and matchKeywords(o.Name, KEYWORDS.locations) then return "location", o.Name end
        return nil
    end)
    if ok2 and k then
        kindCache[o] = {k, a, exp = tick() + KIND_CACHE_TTL, hit = true}
        return k, a
    end
    kindCache[o] = {t = tick(), hit = false}
    return nil
end

-- ═══════════ LOCATION PATH ═══════════
local locationCache = setmetatable({}, {__mode = "k"})
local function getLocation(o)
    local cached = locationCache[o]; if cached then return cached end
    local parts = {}; local cur = o.Parent; local depth = 0
    while cur and cur ~= WS and cur ~= game and depth < 5 do
        if cur:IsA("Folder") or cur:IsA("Model") or cur:IsA("Configuration") then
            local nm = cur.Name
            if #nm > 0 and not nm:match("^%d+$") and not nm:match("^%-?%d+$") then
                table.insert(parts, 1, nm)
            end
        end
        cur = cur.Parent; depth = depth + 1
    end
    local result
    if #parts > 0 then result = table.concat(parts, " / ")
    else
        local p = objPos(o)
        if p then
            local cx = math.floor(p.X / 500) * 500
            local cz = math.floor(p.Z / 500) * 500
            result = ("Зона %d,%d"):format(cx/500, cz/500)
        else result = "Неизвестно" end
    end
    locationCache[o] = result; return result
end

-- ═══════════ STATE MUTATORS ═══════════
local function setSpeed(on, val)
    S.Speed.on = on; if val then S.Speed.val = val end
    untrack("speed")
    if not on then
        local h = getHum(); if h then spcall(function() h.WalkSpeed = 16 end) end; return
    end
    track("speed", RunService.Heartbeat:Connect(function()
        local h = getHum()
        if h then spcall(function() h.WalkSpeed = S.Speed.val end) end
    end))
end
local function setJump(on, val)
    S.Jump.on = on; if val then S.Jump.val = val end
    untrack("jump")
    if not on then
        local h = getHum(); if h then spcall(function() h.UseJumpPower = true; h.JumpPower = 50 end) end; return
    end
    track("jump", RunService.Heartbeat:Connect(function()
        local h = getHum()
        if h then spcall(function() h.UseJumpPower = true; h.JumpPower = S.Jump.val end) end
    end))
end
local function startGod()
    if S._conns.god then return end
    track("god", RunService.Heartbeat:Connect(function()
        if not S.God then return end
        local h = getHum()
        if h then spcall(function() h.MaxHealth = math.huge; h.Health = h.MaxHealth end) end
    end))
end
local function stopGod() untrack("god") end

local function startAFK()
    S.AFK = true
    if S.afkThread then pcall(function() task.cancel(S.afkThread) end) end
    S.afkThread = task.spawn(function()
        while S.AFK do
            task.wait(jitter(60, 0.2))
            if not S.AFK then break end
            pcall(function()
                local vim = game:GetService("VirtualUser")
                vim:CaptureController()
                local p = Vector2.new(math.random(200, 800), math.random(200, 600))
                local p2 = p + Vector2.new(math.random(-60, 60), math.random(-60, 60))
                vim:MoveMouse(p, p2)
                if math.random() < 0.4 then vim:ClickButton1(p2) end
            end)
        end
    end)
    _G.__KAISAR_V590._afkThread = S.afkThread
end
local function stopAFK()
    S.AFK = false
    if S.afkThread then pcall(function() task.cancel(S.afkThread) end); S.afkThread = nil end
end

-- ═══════════ FLY ═══════════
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
            bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            bv.P = 12500; bv.Parent = hrp
        end
        local bg = hrp:FindFirstChild(BG_NAME)
        if not bg then
            bg = Instance.new("BodyGyro"); bg.Name = BG_NAME
            bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
            bg.P = 12500; bg.D = 100; bg.Parent = hrp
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

-- ═══════════ NOCLIP / INVIS / FULLBRIGHT ═══════════
local function startNoclip()
    S.Noclip.on = true; untrack("noclip")
    track("noclip", RunService.Stepped:Connect(function()
        if not S.Noclip.on then return end
        local ch = LP.Character; if not ch then return end
        local saved = S.Noclip.saved
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then
                if saved[p] == nil then saved[p] = p.CanCollide end
                if p.CanCollide then spcall(function() p.CanCollide = false end) end
            end
        end
    end))
end
local function stopNoclip()
    S.Noclip.on = false; untrack("noclip")
    for part, orig in pairs(S.Noclip.saved) do
        if part and part.Parent then spcall(function() part.CanCollide = orig end) end
    end
    S.Noclip.saved = setmetatable({}, {__mode = "k"})
end
local function applyInvisible()
    local ch = LP.Character; if not ch then return end
    local saved = S.Invisible.saved
    for _, p in ipairs(ch:GetDescendants()) do
        if p:IsA("BasePart") then
            if saved[p] == nil then saved[p] = { t = p.Transparency, l = p.LocalTransparencyModifier } end
            spcall(function() p.LocalTransparencyModifier = 1; p.Transparency = 1 end)
        elseif p:IsA("Decal") then
            if saved[p] == nil then saved[p] = { t = p.Transparency } end
            spcall(function() p.Transparency = 1 end)
        end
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
    for obj, orig in pairs(S.Invisible.saved) do
        if obj and obj.Parent then
            if obj:IsA("BasePart") then
                spcall(function() obj.LocalTransparencyModifier = orig.l or 0; obj.Transparency = orig.t or 0 end)
            elseif obj:IsA("Decal") then
                spcall(function() obj.Transparency = orig.t or 0 end)
            end
        end
    end
    S.Invisible.saved = setmetatable({}, {__mode = "k"})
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

-- ═══════════ ESP PLAYERS ═══════════
local function refreshPlayerESP()
    for _, d in pairs(S.ESPPlayers.drawings) do
        if type(d) == "table" then
            for _, obj in pairs(d) do
                if obj and obj.Remove then pcall(function() obj:Remove() end) end
            end
        end
    end
    S.ESPPlayers.drawings = {}
    for _, hl in pairs(S.ESPPlayers.highlights) do
        if hl and hl.Parent then spcall(function() hl:Destroy() end) end
    end
    S.ESPPlayers.highlights = {}
    if not S.ESPPlayers.on then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            if API.Drawing then
                local d = {}
                d.box = Drawing.new("Square"); d.box.Thickness = 2; d.box.Color = C.red
                d.box.Filled = false; d.box.Visible = false
                d.name = Drawing.new("Text"); d.name.Size = 14; d.name.Center = true
                d.name.Outline = true; d.name.Color = C.gold; d.name.Visible = false
                d.healthBar = Drawing.new("Square"); d.healthBar.Thickness = 1
                d.healthBar.Color = C.green; d.healthBar.Filled = true; d.healthBar.Visible = false
                S.ESPPlayers.drawings[plr] = d
            else
                local hl = Instance.new("Highlight")
                hl.FillColor = C.red; hl.OutlineColor = C.gold
                hl.FillTransparency = 0.55; hl.OutlineTransparency = 0
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                spcall(function() hl.Adornee = plr.Character end)
                local parented = false
                spcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
                if not parented then spcall(function() hl.Parent = PlayerGui end) end
                S.ESPPlayers.highlights[plr] = hl
            end
        end
    end
end
local function startPlayerESP()
    S.ESPPlayers.on = true; spcall(refreshPlayerESP)
    if API.Drawing then
        untrack("espDrawLoop")
        track("espDrawLoop", RunService.RenderStepped:Connect(function()
            if not S.ESPPlayers.on then return end
            local cam = WS.CurrentCamera; if not cam then return end
            for plr, d in pairs(S.ESPPlayers.drawings) do
                if plr.Character then
                    local head = plr.Character:FindFirstChild("Head")
                    local root = plr.Character:FindFirstChild("HumanoidRootPart")
                    if head and root then
                        local headPos, onScreen = cam:WorldToViewportPoint(head.Position)
                        local rootPos = cam:WorldToViewportPoint(root.Position)
                        if onScreen and rootPos then
                            local height = math.abs(rootPos.Y - headPos.Y) * 1.5
                            local width = height * 0.6
                            d.box.Size = Vector2.new(width, height)
                            d.box.Position = Vector2.new(headPos.X - width/2, headPos.Y - height*0.3)
                            d.box.Visible = true
                            d.name.Text = plr.Name
                            d.name.Position = Vector2.new(headPos.X, headPos.Y - 20)
                            d.name.Visible = true
                            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                            if hum then
                                local healthPct = hum.Health / math.max(hum.MaxHealth, 1)
                                d.healthBar.Size = Vector2.new(3, height * healthPct)
                                d.healthBar.Position = Vector2.new(headPos.X - width/2 - 6, headPos.Y + height*0.7 - height*healthPct)
                                d.healthBar.Color = healthPct > 0.5 and C.green or (healthPct > 0.25 and C.gold or C.red)
                                d.healthBar.Visible = true
                            end
                        else
                            d.box.Visible = false; d.name.Visible = false; d.healthBar.Visible = false
                        end
                    end
                else
                    d.box.Visible = false; d.name.Visible = false; d.healthBar.Visible = false
                end
            end
        end))
    end
end
local function stopPlayerESP()
    S.ESPPlayers.on = false; untrack("espDrawLoop"); spcall(refreshPlayerESP)
end
track("espPlayerAdded", Players.PlayerAdded:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))
track("espPlayerRemoving", Players.PlayerRemoving:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))

-- ═══════════ FREECAM / ANTIVOID / SPECTATE / ANTIRAGDOLL / CHARSCALE ═══════════
local function startFreecam()
    local cam = WS.CurrentCamera; if not cam then return end
    S.Freecam.on = true; S.Freecam.savedType = cam.CameraType
    S.Freecam.savedCF = cam.CFrame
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
    S.Freecam.on = false; untrack("freecam"); untrack("freecamMouse")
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
local function startSpectate(plr)
    if not plr or not plr.Character then return false end
    S.Spectate.on = true; S.Spectate.target = plr; untrack("spectate")
    track("spectate", RunService.RenderStepped:Connect(function()
        if not S.Spectate.on then return end
        local t = S.Spectate.target
        if not t or not t.Character then return end
        local hrp = t.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local cam = WS.CurrentCamera
        if cam then
            cam.CameraType = Enum.CameraType.Scriptable
            cam.CFrame = hrp.CFrame
        end
    end))
    return true
end
local function stopSpectate()
    local wasOn = S.Spectate.on
    S.Spectate.on = false; S.Spectate.target = nil; untrack("spectate")
    if wasOn and not S.Freecam.on then
        local cam = WS.CurrentCamera
        if cam then cam.CameraType = Enum.CameraType.Custom end
    end
end

-- ═══════════ ONE SHOT v2 — FIX #5 ═══════════
_G.__KAISAR_ONESHOT_ACTIVE = false

local function installOneShotHook()
    if _G.__KAISAR_ONESHOT_HOOK_INSTALLED then return end
    if not (API.hookmetamethod and API.getnamecallmethod) then
        S._lastEventText = "OneShot: hookmetamethod недоступен"
        return
    end
    _G.__KAISAR_ONESHOT_HOOK_INSTALLED = true

    local hooked
    local okH, errH = pcall(function()
        hooked = hookmetamethod(game, "__namecall", function(self, ...)
            -- Всегда пропускаем оригинал, если:
            --  - фича выключена
            --  - хук ещё не получил оригинал (гонка при установке)
            --  - метод не TakeDamage
            --  - цель — не Humanoid или принадлежит игроку
            local function pass()
                if type(hooked) == "function" then
                    return hooked(self, ...)
                end
            end

            if not _G.__KAISAR_ONESHOT_ACTIVE then
                return pass()
            end

            local method
            local okM = pcall(function() method = getnamecallmethod() end)
            if not okM or method ~= "TakeDamage" then
                return pass()
            end

            local okA, isHum = pcall(function() return self:IsA("Humanoid") end)
            if not (okA and isHum) then
                return pass()
            end

            local okB, player = pcall(function()
                return Players:GetPlayerFromCharacter(self.Parent)
            end)
            if okB and player then
                return pass() -- игроков не бьём
            end

            local mh = self.MaxHealth or 100
            local dmg = (type(mh) == "number" and mh < 1e15) and (mh * 1000 + 1e6) or 1e9

            if type(hooked) == "function" then
                return hooked(self, dmg)
            end
        end)
    end)

    if not okH or type(hooked) ~= "function" then
        _G.__KAISAR_ONESHOT_HOOK_INSTALLED = false
        S._lastEventText = "OneShot: hook не установлен: " .. tostring(errH or "?")
        return
    end
end

local _oneShotLast = 0
local _oneShotHumanoids = {}
local _oneShotLastScan = 0

local function maxToolDamage(tool)
    if not tool or not tool.Parent then return end
    spcall(function()
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("ValueBase") then
                local nm = string.lower(d.Name)
                if nm:find("damage") or nm:find("dmg") or nm:find("power")
                   or nm:find("attack") or nm == "hit" then
                    pcall(function() d.Value = 1e9 end)
                end
            end
        end
    end)
    spcall(function()
        for _, attr in ipairs(tool:GetAttributes()) do
            local low = string.lower(attr)
            if low:find("damage") or low:find("dmg") or low:find("power") or low:find("attack") then
                local cur = tool:GetAttribute(attr)
                if type(cur) == "number" then
                    pcall(function() tool:SetAttribute(attr, 1e9) end)
                end
            end
        end
    end)
    spcall(function()
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("BasePart") or d:IsA("Model") then
                for _, attr in ipairs(d:GetAttributes()) do
                    local low = string.lower(attr)
                    if low:find("damage") or low:find("dmg") or low:find("power") then
                        local cur = d:GetAttribute(attr)
                        if type(cur) == "number" then
                            pcall(function() d:SetAttribute(attr, 1e9) end)
                        end
                    end
                end
            end
        end
    end)
end

local function oneShotAuraTick()
    local myChar = LP.Character; if not myChar then return end
    local hrp = myChar:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    local myPos = hrp.Position

    spcall(function()
        for _, c in ipairs(myChar:GetChildren()) do
            if c:IsA("Tool") then maxToolDamage(c) end
        end
    end)

    if tick() - _oneShotLastScan > 1.5 then
        _oneShotLastScan = tick()
        _oneShotHumanoids = {}
        local okD, desc = pcall(function() return WS:GetDescendants() end)
        if okD and desc then
            for _, o in ipairs(desc) do
                if o:IsA("Humanoid") then table.insert(_oneShotHumanoids, o) end
            end
        end
    end

    for _, o in ipairs(_oneShotHumanoids) do
        if o.Parent and o.Health > 0 then
            local parent = o.Parent
            if not Players:GetPlayerFromCharacter(parent) then
                local root = parent:FindFirstChild("HumanoidRootPart") or parent:FindFirstChildWhichIsA("BasePart")
                if root and (root.Position - myPos).Magnitude <= 50 then
                    spcall(function()
                        local mh = o.MaxHealth or 100
                        local dmg = (type(mh) == "number" and mh < 1e15) and (mh * 1000 + 1e6) or 1e9
                        if o.TakeDamage then pcall(function() o:TakeDamage(dmg) end) end
                        if o.Health > 0 then pcall(function() o.Health = 0 end) end
                        pcall(function() o:ChangeState(Enum.HumanoidStateType.Dead) end)
                    end)
                end
            end
        end
    end
end

local function startOneShot()
    S.OneShot.on = true
    _G.__KAISAR_ONESHOT_ACTIVE = true
    installOneShotHook()
    untrack("oneshotAura")
    track("oneshotAura", RunService.Heartbeat:Connect(function()
        if not S.OneShot.on then return end
        if tick() - _oneShotLast < 0.1 then return end
        _oneShotLast = tick()
        spcall(oneShotAuraTick)
    end))
    untrack("oneshotEquip")
    track("oneshotEquip", LP.CharacterAdded:Connect(function()
        task.wait(0.5)
        if S.OneShot.on then
            local ch = LP.Character
            if ch then
                for _, c in ipairs(ch:GetChildren()) do
                    if c:IsA("Tool") then maxToolDamage(c) end
                end
            end
        end
    end))
end

local function stopOneShot()
    S.OneShot.on = false
    _G.__KAISAR_ONESHOT_ACTIVE = false
    untrack("oneshotAura")
    untrack("oneshotEquip")
end

-- ═══════════ TELEPORT MODES ═══════════
local function tpRun(targetPos)
    local r = getRoot()
    if not r then return false end
    local from = r.Position
    local dist = (targetPos - from).Magnitude
    if dist < 0.5 then return true end
    local dir = (targetPos - from).Unit
    local hum = getHum()
    local oldSpeed = hum and hum.WalkSpeed or 16
    if hum then spcall(function() hum.WalkSpeed = 1000 end) end
    local bv = Instance.new("BodyVelocity")
    bv.Name = "KaisarTPRun"
    bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bv.P = 1e7
    bv.Velocity = dir * 1e7
    bv.Parent = r
    local startT = tick()
    local arrived = false
    while tick() - startT < 1.0 do
        if not r.Parent then break end
        local rp = r.Position
        if (rp - targetPos).Magnitude < 3 then arrived = true; break end
        task.wait()
    end
    bv:Destroy()
    if hum then spcall(function() hum.WalkSpeed = oldSpeed end) end
    r.CFrame = CFrame.new(targetPos)
    r.AssemblyLinearVelocity = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero
    return arrived
end

local function tpFly(targetPos)
    local r = getRoot()
    if not r then return false end
    local from = r.Position
    local dist = (targetPos - from).Magnitude
    if dist < 0.5 then return true end
    local wasFly = S.Fly.on
    local oldFlySpeed = S.Fly.speed
    if not wasFly then startFly() end
    S.Fly.speed = 1e7
    task.wait(0.05)
    local bv = r:FindFirstChild(BV_NAME)
    if bv then
        local dir = (targetPos - from).Unit
        bv.Velocity = dir * 1e7
    end
    local startT = tick()
    local arrived = false
    while tick() - startT < 1.0 do
        if not r.Parent then break end
        local cur = r.Position
        if (cur - targetPos).Magnitude < 3 then arrived = true; break end
        local bv2 = r:FindFirstChild(BV_NAME)
        if bv2 and (cur - targetPos).Magnitude > 3 then
            local d = (targetPos - cur).Unit
            bv2.Velocity = d * 1e7
        end
        task.wait()
    end
    S.Fly.speed = oldFlySpeed
    if not wasFly then stopFly() end
    r.CFrame = CFrame.new(targetPos)
    r.AssemblyLinearVelocity = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero
    return arrived
end

local function tpTo(p)
    if not p or not getRoot() then return false end
    local t0 = tick(); S.Prof.tpCount = S.Prof.tpCount + 1
    local okTp = false
    if S.TPMode == "run" then
        okTp = tpRun(p)
    elseif S.TPMode == "fly" then
        okTp = tpFly(p)
    else
        local r = getRoot()
        if r then
            spcall(function()
                r.CFrame = CFrame.new(p)
                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
            end)
            okTp = true
        end
    end
    S.Prof.tpMs = S.Prof.tpMs * 0.9 + (tick() - t0) * 1000 * 0.1
    return okTp
end

local function startClickTP()
    S.ClickTP.on = true; local mouse = LP:GetMouse(); untrack("clicktp")
    track("clicktp", mouse.Button1Down:Connect(function()
        if not S.ClickTP.on then return end
        local ok2, focus = pcall(function() return UIS:GetFocusedTextBox() end)
        if ok2 and focus then return end
        local target = mouse.Hit
        if target then
            local r = getRoot()
            if r then
                tpTo(target.Position + Vector3.new(0, 3, 0))
                sound(SFX.tp)
            end
        end
    end))
end
local function stopClickTP() S.ClickTP.on = false; untrack("clicktp") end

-- ═══════════ TP SPAWN ═══════════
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

-- ═══════════ VISUAL FX ═══════════
local gui, tpFlash, tpBurst
local pulseRing, pulseStroke, pulseTween, pulseStrokeTween, pulseBusy, pulseGen = nil, nil, nil, nil, false, 0

local function ensurePulseRing()
    if pulseRing and pulseRing.Parent then return end
    pulseRing = mk("Frame", {
        Size = UDim2.new(0, 80, 0, 80), Position = UDim2.new(0.5, -40, 0.5, -40),
        BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 151, Visible = false,
    }, gui)
    round(pulseRing, 40)
    pulseStroke = stroke(pulseRing, C.cyan, 4, 0)
end

local function screenPulse(col, big)
    pulseGen = pulseGen + 1
    local myGen = pulseGen
    spcall(function()
        ensurePulseRing()
        if pulseTween then pcall(function() pulseTween:Cancel() end) end
        if pulseStrokeTween then pcall(function() pulseStrokeTween:Cancel() end) end
        pulseBusy = true
        local startSize = big and 120 or 80
        local endSize = big and 700 or 520
        pulseRing.Size = UDim2.new(0, startSize, 0, startSize)
        pulseRing.Position = UDim2.new(0.5, -startSize/2, 0.5, -startSize/2)
        pulseRing.Visible = true
        if pulseStroke then pulseStroke.Color = col or C.cyan; pulseStroke.Thickness = big and 6 or 4; pulseStroke.Transparency = 0 end
        local dur = big and 0.75 or 0.55
        pulseTween = TweenSvc:Create(pulseRing, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.new(0, endSize, 0, endSize),
            Position = UDim2.new(0.5, -endSize/2, 0.5, -endSize/2),
        })
        pulseTween:Play()
        if pulseStroke then
            pulseStrokeTween = TweenSvc:Create(pulseStroke, TweenInfo.new(dur), {Transparency = 1})
            pulseStrokeTween:Play()
        end
        task.delay(dur + 0.1, function()
            if pulseGen == myGen then
                pulseBusy = false
                if pulseRing then spcall(function() pulseRing.Visible = false end) end
            end
        end)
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
    local t0 = tick(); S.Prof.tpCount = S.Prof.tpCount + 1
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
    S.Prof.tpMs = S.Prof.tpMs * 0.9 + (tick() - t0) * 1000 * 0.1
    S.TPCount = S.TPCount + 1
    S.ScanStats.tpBackCount = S.ScanStats.tpBackCount + 1
    S._lastEventText = ("↩ спавн (%s)"):format(channel or "вручную")
    if not silent then
        if isGrab then visualGrabBurst(); sound(SFX.ok)
        else screenPulse(C.cyan, false); sound(SFX.spawn) end
    end
    return true
end

-- ═══════════ Q-TP HOTKEY ═══════════
local function doQTPSpawn()
    if not S.Hotkeys.QTPSpawn then return end
    local now = tick()
    if now - S.Hotkeys.lastQTP < S.Hotkeys.QTPSpawnCooldown then return end
    S.Hotkeys.lastQTP = now
    forceTPSpawn(false, false, "Q-хоткей")
end

track("hotkeyQ", UIS.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    local ok2, focus = pcall(function() return UIS:GetFocusedTextBox() end)
    if ok2 and focus then return end
    if input.KeyCode == Enum.KeyCode.Q then
        spcall(doQTPSpawn)
    end
end))

track("charAdded", LP.CharacterAdded:Connect(function()
    task.wait(0.6)
    if S.God then startGod() end
    if not S.SpawnPos then autoSpawn() end
    if S.Invisible.on then task.wait(0.3); applyInvisible() end
    if S.CharScale.on then task.wait(0.3); applyCharScale() end
end))

_G.__KAISAR_V590._charWatchdogRun = true
_G.__KAISAR_V590._charWatchdog = task.spawn(function()
    while _G.__KAISAR_V590 and _G.__KAISAR_V590._charWatchdogRun do
        task.wait(5)
        if not _G.__KAISAR_V590 or not _G.__KAISAR_V590._charWatchdogRun then break end
        if not S._conns.charAdded then
            spcall(function()
                track("charAdded", LP.CharacterAdded:Connect(function()
                    task.wait(0.6)
                    if S.God then startGod() end
                    if not S.SpawnPos then autoSpawn() end
                    if S.Invisible.on then task.wait(0.3); applyInvisible() end
                    if S.CharScale.on then task.wait(0.3); applyCharScale() end
                end))
            end)
        end
    end
end)

-- ═══════════ SCAN ENGINE ═══════════
local refreshItemList, locDD

local function scanAllProgressive(onProgress)
    S.ScanAbort = false
    local t0 = tick()
    S.Items = {}
    S.ScanStats.byKind = {fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0, npc=0, location=0}
    local r = getRoot()
    if not r then return 0 end
    local myPos = r.Position

    kindCache = setmetatable({}, {__mode = "k"})
    locationCache = setmetatable({}, {__mode = "k"})

    local candidates, seen = {}, {}
    local desc_ok, desc = pcall(function() return WS:GetDescendants() end)
    if desc_ok and desc then
        for i, o in ipairs(desc) do
            if not seen[o] then seen[o] = true; table.insert(candidates, o) end
            if i % 200 == 0 then task.wait() end
        end
    end

    local total = #candidates
    S.ScanStats.lastScanTotal = total
    local found = 0
    local uid = 0
    local myChar = LP.Character
    local bp = getBP()
    local skipRoots = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then table.insert(skipRoots, plr.Character) end
    end

    local locationSet = {}
    for i = 1, total do
        if S.ScanAbort then break end
        if i % 200 == 0 then
            myChar = LP.Character
            local r2 = getRoot()
            if r2 then myPos = r2.Position end
        end
        local o = candidates[i]
        spcall(function()
            if o == WS then return end
            if myChar and o:IsDescendantOf(myChar) then return end
            if bp and o:IsDescendantOf(bp) then return end
            for _, sr0 in ipairs(skipRoots) do
                if o:IsDescendantOf(sr0) then return end
            end
            local kind, action = detectKind(o)
            if not kind then return end
            if not PICKABLE_KINDS[kind] and kind ~= "npc" and kind ~= "location" then return end
            local p = objPos(o)
            if not p then return end
            local d = (p - myPos).Magnitude
            if d > S.ScanRange then return end
            local loc = getLocation(o)
            local key
            if kind == "npc" then
                key = o:GetFullName()
            else
                key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
            end
            uid = uid + 1
            table.insert(S.Items, {
                uid=uid, obj=o, pos=p, dist=d, name=o.Name, key=key,
                kind=kind, action=action, location=loc,
            })
            found = found + 1
            if S.ScanStats.byKind[kind] then
                S.ScanStats.byKind[kind] = S.ScanStats.byKind[kind] + 1
            end
            locationSet[loc] = true
        end)
        if i % 400 == 0 then
            S.ScanStats.lastScanProgress = i
            S.ScanStats.lastScanFound = found
            if onProgress then spcall(onProgress, i, total, found) end
            task.wait()
        end
    end

    local locCount = 0
    for _ in pairs(locationSet) do locCount = locCount + 1 end
    S.ScanStats.locations = locCount

    table.sort(S.Items, function(a, b) return a.dist < b.dist end)
    S.ScanStats.objects = total
    S.ScanStats.found = found
    S.ScanStats.time = tick() - t0
    S.Prof.scanMs = S.ScanStats.time * 1000
    S.Prof.lastScanAt = tick()
    S.ScanStats.lastScanProgress = total
    S.ScanStats.lastScanFound = found
    if onProgress then spcall(onProgress, total, total, found) end
    return found
end

-- ═══════════ GRAB + VERIFY — FIX #3 (без continue) ═══════════
local function grabAndVerify(o, holdBarFrame, holdBarFill)
    if not o or not o.Parent then return false, "пропал" end
    if not isAlive() then return false, "мёртв" end

    local now = tick()
    local minGap = jitter(S.Det.PromptCooldown, 0.4)
    if now - S.Det.lastPrompt < minGap then
        task.wait(minGap - (now - S.Det.lastPrompt))
    end
    S.Det.lastPrompt = tick()

    local t0 = tick(); S.Prof.grabCount = S.Prof.grabCount + 1
    local tpHappened = false
    local function tpBackIfPossible(channel)
        if tpHappened then return end
        if not S.SpawnPos then return end
        tpHappened = true
        spcall(function() forceTPSpawn(false, true, channel or "grab") end)
        S.ScanStats.grabHeld = S.ScanStats.grabHeld + 1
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
            -- FIX #3: было "if not ... then continue end" — заменено вложенным if
            if prompt.Parent and prompt.Enabled then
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
                S.ScanStats.grabHoldDuration = holdDur
                local activated = false
                local fired = false

                if API.fireproximityprompt then
                    local okFire = spcall(function() fireproximityprompt(prompt) end)
                    if okFire then
                        fired = true
                        task.wait(0.3)
                        if not prompt.Parent or not prompt.Enabled then
                            activated = true
                            tpBackIfPossible("grab-prompt")
                        end
                    end
                end

                if not activated and not fired and prompt.Parent and prompt.Enabled then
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

                if activated or fired then
                    if not activated then
                        activated = true
                        tpBackIfPossible("grab-prompt-fired")
                    end
                    S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
                    return true, "prompt"
                end
            end
        end
    end

    local clicks = {}
    spcall(function()
        for _, d in ipairs(o:GetDescendants()) do
            if d:IsA("ClickDetector") and d.Enabled ~= false then table.insert(clicks, d) end
        end
    end)
    if #clicks > 0 and API.fireclickdetector then
        for _, cd in ipairs(clicks) do
            spcall(function() fireclickdetector(cd, 10) end)
            task.wait(0.1)
        end
        task.wait(0.3)
        tpBackIfPossible("grab-click")
        S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
        return true, "click"
    end

    if API.firetouchinterest then
        local myChar = LP.Character
        if myChar then
            local myPart = myChar:FindFirstChild("HumanoidRootPart") or myChar:FindFirstChildWhichIsA("BasePart")
            local touchPart = nil
            if o:IsA("BasePart") then touchPart = o
            elseif o:IsA("Model") then touchPart = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart") end
            if myPart and touchPart then
                spcall(function() firetouchinterest(touchPart, myPart, 0) end)
                task.wait(0.05)
                spcall(function() firetouchinterest(touchPart, myPart, 1) end)
                task.wait(0.15)
                tpBackIfPossible("grab-touch")
                S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
                return true, "touch"
            end
        end
    end

    S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
    return false, "нет пути"
end

local function stealOne(item, holdBarFrame, holdBarFill)
    if not item or not item.obj or not item.obj.Parent then return false, "пропал" end
    if not getRoot() then return false, "нет персонажа" end
    if not S.SpawnPos then
        if not autoSpawn() then return false, "спавн не задан" end
    end
    S.ScanStats.grabAttempt = S.ScanStats.grabAttempt + 1
    sound(SFX.tp)
    local grabPos = item.pos + Vector3.new(0, 2, 0)
    tpTo(grabPos)
    task.wait(0.05)
    local okG, why = grabAndVerify(item.obj, holdBarFrame, holdBarFill)
    task.wait(0.25)
    if okG then
        S.Total = S.Total + 1
        S.SessionTaken = S.SessionTaken + 1
        if not S.Progress[item.key] then S.Progress[item.key] = true end
        if S.ItemESP.on and item.uid then
            spcall(function()
                local hl = S.ItemESP.highlights[item.uid]
                if hl and hl.Parent then hl:Destroy() end
                S.ItemESP.highlights[item.uid] = nil
                local bb = S.ItemESP.billboards[item.uid]
                if bb and bb.Parent then bb:Destroy() end
                S.ItemESP.billboards[item.uid] = nil
            end)
        end
        if S._itemRows and S._itemRows[item.uid] then
            local r2 = S._itemRows[item.uid]
            if r2.nm then r2.nm.TextColor3 = C.green end
            if r2.markBtn then
                r2.markBtn.Text = "✓"
                r2.markBtn.BackgroundColor3 = C.green
            end
        end
        return true, "ok"
    end
    return false, why or "провал"
end

-- ═══════════ AUTOFARM v2 — FIX #4 (без continue) ═══════════
local AUTOFARM_MAX_RETRIES = 3
local _afSaveTick = 0

local function pickAutofarmTarget()
    local myChar = LP.Character; if not myChar then return nil end
    local hrp = myChar:FindFirstChild("HumanoidRootPart"); if not hrp then return nil end
    local myPos = hrp.Position
    local best, bestScore = nil, math.huge
    local mode = S.AutoFarm.mode
    for _, item in ipairs(S.Items) do
        if item.obj and item.obj.Parent and not S.Progress[item.key] and item.kind ~= "location" then
            local fails = S.AutoFarm.failed[item.key] or 0
            if fails < AUTOFARM_MAX_RETRIES then
                if mode == "all" or mode == item.kind then
                    local score = item.dist or ((item.pos - myPos).Magnitude)
                    if score < bestScore then best = item; bestScore = score end
                end
            end
        end
    end
    return best
end

local function autoFarmStats()
    local total, taken, failed = 0, 0, 0
    for _, item in ipairs(S.Items) do
        if item.kind ~= "location" then
            total = total + 1
            if S.Progress[item.key] then taken = taken + 1
            elseif (S.AutoFarm.failed[item.key] or 0) >= AUTOFARM_MAX_RETRIES then
                failed = failed + 1
            end
        end
    end
    return total, taken, failed
end

-- FIX #4: было четыре continue — переведено на вложенные if/else
local function autoFarmLoop()
    S._lastEventText = "Автофарм: старт"
    while S.AutoFarm.on do
        if not isAlive() or not getRoot() then
            task.wait(0.5)
        else
            local target = pickAutofarmTarget()
            if target then
                local okG, why = stealOne(target, nil, nil)
                if okG then
                    S.AutoFarm.failed[target.key] = nil
                    local t, tk, fl = autoFarmStats()
                    S._lastEventText = ("Автофарм ✓ %s | %d/%d (✗%d)"):format(target.name, tk, t, fl)
                else
                    local cur = (S.AutoFarm.failed[target.key] or 0) + 1
                    S.AutoFarm.failed[target.key] = cur
                    S._lastEventText = ("Автофарм ✗ %s (%s) ×%d"):format(target.name, tostring(why), cur)
                end

                if tick() - _afSaveTick > 5 then
                    saveProg()
                    _afSaveTick = tick()
                end

                task.wait(S.AutoFarm.delay)
            else
                if S.ScanRunning then
                    task.wait(0.3)
                else
                    local total, taken, failed = autoFarmStats()
                    if total > 0 and taken + failed >= total then
                        S.AutoFarm.failed = {}
                        S._lastEventText = "Автофарм: полный проход, сброс провалов"
                    end
                    S._lastEventText = "Автофарм: пересканирование..."
                    scanAllProgressive(nil)
                    if locDD then spcall(locDD.Refresh) end
                    if refreshItemList then spcall(refreshItemList) end
                    if S.ItemESP.on and refreshItemESP then spcall(refreshItemESP) end
                    task.wait(0.8)
                end
            end
        end
    end
end

local function startAutoFarm()
    if S.AutoFarm.thread then return end
    S.AutoFarm.on = true
    _afSaveTick = tick()
    S.AutoFarm.thread = task.spawn(function()
        spcall(autoFarmLoop)
        S.AutoFarm.thread = nil
        saveProg()
        S._lastEventText = "Автофарм: стоп"
    end)
    _G.__KAISAR_V590._autoFarmThread = S.AutoFarm.thread
end

local function stopAutoFarm()
    S.AutoFarm.on = false
    if S.AutoFarm.thread then
        pcall(function() task.cancel(S.AutoFarm.thread) end)
        S.AutoFarm.thread = nil
    end
end

-- ═══════════ UI BUILD ═══════════
gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
gui.Parent = PlayerGui
gui.IgnoreGuiInset = true
_G.__KAISAR_V590._gui = gui

tpFlash = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 150 }, gui)
tpBurst = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.green, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 152 }, gui)

-- ═══════════ ITEM ESP ═══════════
local ESP_MAX_ITEMS = 150
local refreshItemESP
local function startItemESP() S.ItemESP.on = true; if refreshItemESP then spcall(refreshItemESP) end end
local function stopItemESP() S.ItemESP.on = false; if refreshItemESP then spcall(refreshItemESP) end end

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
    for _, d in pairs(S.ItemESP.drawings) do
        if type(d) == "table" then
            for _, obj in pairs(d) do
                if obj and obj.Remove then pcall(function() obj:Remove() end) end
            end
        end
    end
    S.ItemESP.drawings = {}

    if not S.ItemESP.on then return end

    local candidates = {}
    for _, item in ipairs(S.Items) do
        if item.obj and item.obj.Parent then table.insert(candidates, item) end
    end
    table.sort(candidates, function(a, b) return a.dist < b.dist end)

    local created = 0
    for i, item in ipairs(candidates) do
        if created >= ESP_MAX_ITEMS then break end
        local adornee = getAdornee(item)
        if adornee then
            local kInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
            local taken = S.Progress[item.key] == true
            local id = item.uid or item.key

            local hl = Instance.new("Highlight")
            hl.FillColor = taken and C.green or kInfo.color
            hl.OutlineColor = C.gold
            hl.FillTransparency = 0.55; hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            spcall(function() hl.Adornee = adornee end)
            local parented = false
            pcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
            if not parented then pcall(function() hl.Parent = PlayerGui end) end
            S.ItemESP.highlights[id] = hl

            if adornee:IsA("BasePart") then
                local bg = Instance.new("BillboardGui")
                bg.Adornee = adornee
                bg.Size = UDim2.new(0, 130, 0, 46)
                bg.AlwaysOnTop = true
                bg.StudsOffset = Vector3.new(0, 3.5, 0)
                bg.MaxDistance = 500
                bg.LightInfluence = 0

                local nameLbl = Instance.new("TextLabel")
                nameLbl.Size = UDim2.new(1, 0, 0.42, 0); nameLbl.Position = UDim2.new(0, 0, 0, 0)
                nameLbl.BackgroundTransparency = 1
                nameLbl.Text = item.name
                nameLbl.TextColor3 = taken and C.green or kInfo.color
                nameLbl.TextStrokeTransparency = 0
                nameLbl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
                nameLbl.Font = Enum.Font.GothamBold; nameLbl.TextSize = 10
                nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
                nameLbl.Parent = bg

                local locLbl = Instance.new("TextLabel")
                locLbl.Size = UDim2.new(1, 0, 0.3, 0); locLbl.Position = UDim2.new(0, 0, 0.42, 0)
                locLbl.BackgroundTransparency = 1
                locLbl.Text = item.location or "?"
                locLbl.TextColor3 = C.text2
                locLbl.TextStrokeTransparency = 0
                locLbl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
                locLbl.Font = Enum.Font.GothamMedium; locLbl.TextSize = 8
                locLbl.TextTruncate = Enum.TextTruncate.AtEnd
                locLbl.Parent = bg

                local distLbl = Instance.new("TextLabel")
                distLbl.Size = UDim2.new(1, 0, 0.28, 0); distLbl.Position = UDim2.new(0, 0, 0.72, 0)
                distLbl.BackgroundTransparency = 1
                distLbl.Text = fmtDist(item.dist)
                distLbl.TextColor3 = C.cyan
                distLbl.TextStrokeTransparency = 0
                distLbl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
                distLbl.Font = Enum.Font.GothamBold; distLbl.TextSize = 9
                distLbl.Parent = bg

                bg.Parent = gui
                S.ItemESP.billboards[id] = bg
            end
            created = created + 1
        end
        if i % 15 == 0 then task.wait() end
    end
end

-- ═══════════ HOLD BAR / LOAD OVERLAY ═══════════
local holdBarFrame = mk("Frame", {
    Size = UDim2.new(0, 300, 0, 14), Position = UDim2.new(0.5, -150, 1, -80),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 160, Visible = false,
}, gui)
round(holdBarFrame, 7); stroke(holdBarFrame, C.cyan, 2, 0)
local holdBarFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.cyan,
    BorderSizePixel = 0, ZIndex = 161 }, holdBarFrame)
round(holdBarFill, 7); grad(holdBarFill, C.cyan, C.green, 0)
mk("TextLabel", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, -1, -6),
    BackgroundTransparency = 1, Text = "УДЕРЖИВАЙ E", TextColor3 = C.cyan,
    Font = Enum.Font.GothamBlack, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 161 }, holdBarFrame)

local loadOverlay = mk("Frame", {
    Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = Color3.fromRGB(0,0,0), BackgroundTransparency = 0.4,
    BorderSizePixel = 0, ZIndex = 200, Visible = false,
}, gui)
local loadCard = mk("Frame", {
    Size = UDim2.new(0, 380, 0, 230), Position = UDim2.new(0.5, -190, 0.5, -115),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 201,
}, loadOverlay)
round(loadCard, 16); stroke(loadCard, C.accent, 2, 0)
local loadIcon = mk("TextLabel", { Size = UDim2.new(0, 50, 0, 50), Position = UDim2.new(0, 20, 0, 24),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "🔍", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBlack, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 203 }, loadCard)
round(loadIcon, 12); gradTri(loadIcon, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1, -90, 0, 26), Position = UDim2.new(0, 82, 0, 26),
    BackgroundTransparency = 1, Text = "Сканирование...", TextColor3 = C.text,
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
    BackgroundTransparency = 1, Text = "Найдено: 0", TextColor3 = C.gold,
    Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadKindBreakdown = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 18), Position = UDim2.new(0, 20, 0, 162),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.cyan,
    Font = Enum.Font.GothamMedium, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)

local function showLoadOverlay()
    spcall(function()
        loadOverlay.Visible = true; loadOverlay.BackgroundTransparency = 0.4
        loadProgFill.Size = UDim2.new(0, 0, 1, 0); loadCount.Text = "0 / 0"
        loadFound.Text = "Найдено: 0"; loadKindBreakdown.Text = ""
    end)
    task.delay(90, function()
        if loadOverlay and loadOverlay.Visible and not S.ScanRunning then
            spcall(function() loadOverlay.Visible = false end)
        end
    end)
end
local function updateLoadProgress(i, total, found)
    spcall(function()
        local pct = total > 0 and (i/total) or 0
        loadProgFill.Size = UDim2.new(pct, 0, 1, 0)
        loadCount.Text = ("%d / %d  (%.0f%%)"):format(i, total, pct*100)
        loadFound.Text = ("Найдено: %d"):format(found)
        local bk = S.ScanStats.byKind
        loadKindBreakdown.Text = ("🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d 👤%d 📍%d"):format(
            bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0,
            bk.tool or 0, bk.touch or 0, bk.npc or 0, bk.location or 0)
    end)
end
local function hideLoadOverlay()
    spcall(function() loadOverlay.Visible = false end)
end

-- ═══════════ MAIN WINDOW ═══════════
local WIN_W, WIN_H = 580, 860
local COLL_W, COLL_H = 300, 54

local winX = S.WinXSaved and S.WinX or 100
local winY = S.WinYSaved and S.WinY or 100
local win = mk("Frame", {
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0, winX, 0, winY),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1,
}, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = C.card,
    BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 16)
local accentBar = mk("Frame", { Size = UDim2.new(1, -8, 0, 3), Position = UDim2.new(0, 4, 0, 0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.accent2, 0)

local logoF = mk("Frame", { Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(0, 14, 0, 10),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 12); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 22, ZIndex = 4 }, logoF)

mk("TextLabel", { Size = UDim2.new(0, 260, 0, 22), Position = UDim2.new(0, 64, 0, 8),
    BackgroundTransparency = 1, Text = "KAISAR", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

local verBadge = mk("TextLabel", { Size = UDim2.new(0, 46, 0, 16), Position = UDim2.new(0, 130, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v59.1", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, header)
round(verBadge, 4)

local statusL = mk("TextLabel", { Size = UDim2.new(0, 240, 0, 18), Position = UDim2.new(0, 14, 0.5, -9),
    BackgroundTransparency = 1, Text = "ожидание", TextColor3 = C.cyan,
    Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
    Visible = false, ZIndex = 3 }, header)

local setMinimized
local function mkHeaderBtn(text, x, cb, col)
    local b = mk("TextButton", { Size = UDim2.new(0, 28, 0, 28), Position = UDim2.new(1, x, 0.5, -14),
        BackgroundColor3 = col or C.card2, BorderSizePixel = 0, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false, Active = true, ZIndex = 4 }, header)
    round(b, 8); stroke(b, C.border, 1)
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end

-- ═══════════ CLEANUP ═══════════
local function cleanupAll()
    pcall(stopAutoFarm)
    if S.ScanThread then pcall(function() task.cancel(S.ScanThread) end); S.ScanThread = nil end
    if S.afkThread then pcall(function() task.cancel(S.afkThread) end); S.afkThread = nil end
    pcall(stopOneShot)
    pcall(stopFly); pcall(stopFreecam); pcall(stopSpectate)
    pcall(stopNoclip); pcall(stopInvisible); pcall(stopFullbright)
    pcall(stopAntiVoid); pcall(stopClickTP); pcall(stopAntiRagdoll)
    pcall(stopCharScale); pcall(stopGod)
    pcall(setSpeed, false); pcall(setJump, false)
    pcall(stopItemESP); pcall(stopPlayerESP)
    S.God = false; S.AFK = false
    S.ScanRunning = false; S.ScanAbort = true; S.ScanComplete = false
    S.AutoFarm.on = false
    if _G.__KAISAR_V590 then _G.__KAISAR_V590._charWatchdogRun = false end
    if _G.__KAISAR_V590 and _G.__KAISAR_V590._charWatchdog then
        pcall(function() task.cancel(_G.__KAISAR_V590._charWatchdog) end)
    end
    spcall(function() loadOverlay.Visible = false end)
    disconnectAll()
end
_G.__KAISAR_V590._cleanup = cleanupAll

local minBtn = mkHeaderBtn("−", -64, function() setMinimized(not S.Minimized) end)
local closeBtn = mkHeaderBtn("✕", -32, function()
    saveCfg(); saveProg(); cleanupAll(); gui:Destroy(); _G.__KAISAR_V590 = nil
end, C.red)

local progBg = mk("Frame", { Size = UDim2.new(1, -24, 0, 4), Position = UDim2.new(0, 12, 0, 56),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 3 }, header)
round(progBg, 2)
local progressBar = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 4 }, progBg)
round(progressBar, 2); gradTri(progressBar, C.green, C.cyan, C.accent, 0)

-- ═══════════ TABS ═══════════
local TAB_COUNT = 4
local tabBar = mk("Frame", { Size = UDim2.new(1, -24, 0, 40), Position = UDim2.new(0, 12, 0, 68),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(tabBar, 12); stroke(tabBar, C.border, 1, 0.4); pad(tabBar, 4)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, tabBar)

local tabFrames, tabButtons = {}, {}
local contentHost = mk("Frame", { Size = UDim2.new(1, -20, 1, -120), Position = UDim2.new(0, 10, 0, 114),
    BackgroundTransparency = 1, ZIndex = 2 }, win)

local function makeScroll()
    local sf = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 4,
        ScrollBarImageColor3 = C.accent, ZIndex = 2, Visible = false }, contentHost)
    pcall(function() sf.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, sf)
    return sf
end

local function switchTab(name)
    if not tabFrames[name] then name = "farm" end
    S.ActiveTab = name
    for k, f in pairs(tabFrames) do f.Visible = (k == name) end
    for k, b in pairs(tabButtons) do
        spcall(function()
            if k == name then tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
            else tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.card2, TextColor3 = C.text2}) end
        end)
    end
    saveCfg()
end
local function addTab(name, label, icon)
    local btn = mk("TextButton", { Size = UDim2.new(1/TAB_COUNT, -4, 1, 0),
        BackgroundColor3 = C.card2, BorderSizePixel = 0,
        Text = (icon or "").." "..label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false, Active = true, ZIndex = 3 }, tabBar)
    round(btn, 8)
    btn.MouseButton1Click:Connect(function() switchTab(name) end)
    tabButtons[name] = btn
    local sf = makeScroll(); tabFrames[name] = sf
    return sf
end

local tabFarm = addTab("farm", "Фарм", "🔍")
local tabAdmin = addTab("admin", "Админ", "👑")
local tabAuto = addTab("auto", "Автофарм", "🤖")
local tabKeys = addTab("keys", "Клавиши", "⌨️")

setMinimized = function(v)
    S.Minimized = v; saveCfg()
    if v then
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, COLL_W, 0, COLL_H)})
        contentHost.Visible = false; tabBar.Visible = false
        logoF.Visible = false; verBadge.Visible = false; progBg.Visible = false
        statusL.Visible = true; minBtn.Text = "+"
        statusL.Text = ("Kaisar · %d поз."):format(#S.Items)
    else
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, WIN_W, 0, WIN_H)})
        contentHost.Visible = true; tabBar.Visible = true
        logoF.Visible = true; verBadge.Visible = true; progBg.Visible = true
        statusL.Visible = false; minBtn.Text = "−"
    end
end

do
    local drag, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            drag = true; ds = i.Position; sp = win.Position
        end
    end)
    track("uiDragEnd", UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 and drag then
            drag = false
            S.WinX = win.Position.X.Offset; S.WinY = win.Position.Y.Offset
            S.WinXSaved = true; S.WinYSaved = true
            saveCfg()
        end
    end))
    track("uiDragMove", UIS.InputChanged:Connect(function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end))
end

-- ═══════════ UI PRIMITIVES ═══════════
local function section(parent, txt, icon, order, col)
    local f = mk("Frame", { Size = UDim2.new(1,0,0,28), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(f, 10); stroke(f, C.border2, 1, 0.5)
    local bar = mk("Frame", { Size = UDim2.new(0, 4, 0, 16), Position = UDim2.new(0, 12, 0.5, -8),
        BackgroundColor3 = col or C.accent, BorderSizePixel = 0, ZIndex = 4 }, f)
    round(bar, 2); grad(bar, col or C.accent, C.cyan, 90)
    mk("TextLabel", { Size = UDim2.new(1, -32, 1, 0), Position = UDim2.new(0, 26, 0, 0),
        BackgroundTransparency = 1, Text = (icon and icon.."  " or "")..txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, f)
end
local function toggle(parent, label, init, cb, order)
    local card = mk("Frame", { Size = UDim2.new(1,0,0,42), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 10); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-76,1,0), Position = UDim2.new(0, 16, 0, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local trackF = mk("Frame", { Size = UDim2.new(0, 46, 0, 24), Position = UDim2.new(1,-56,0.5,-12),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(trackF, 12); local trSt = stroke(trackF, C.border2, 1, 0.4)
    local knob = mk("Frame", { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(0, 3, 0.5, -9),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 5 }, trackF)
    round(knob, 9)
    local click = mk("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
        Text = "", Active = true, ZIndex = 6 }, card)
    local st = { Value = init or false }
    local function render()
        if st.Value then
            tween(trackF, TweenInfo.new(0.18), {BackgroundColor3 = C.green})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(1,-21,0.5,-9), BackgroundColor3 = Color3.new(1,1,1)})
            spcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.green}) end)
        else
            tween(trackF, TweenInfo.new(0.18), {BackgroundColor3 = C.bgDeep})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(0,3,0.5,-9), BackgroundColor3 = C.dim})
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
local slider_conn_seq = 0
local function slider(parent, label, minv, maxv, def, cb, order, decimals)
    decimals = decimals or 0
    local card = mk("Frame", { Size = UDim2.new(1,0,0,50), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 10); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-96,0,14), Position = UDim2.new(0, 16, 0, 6),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local vlbl = mk("TextLabel", { Size = UDim2.new(0, 80, 0, 14), Position = UDim2.new(1,-96,0,6),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.cyan,
        Font = Enum.Font.GothamBlack, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 }, card)
    local trackF = mk("Frame", { Size = UDim2.new(1,-32,0,6), Position = UDim2.new(0, 16, 0, 32),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(trackF, 3)
    local fill = mk("Frame", { Size = UDim2.new(0,0,1,0), BackgroundColor3 = C.accent,
        BorderSizePixel = 0, ZIndex = 5 }, trackF)
    round(fill, 3); grad(fill, C.accent, C.cyan, 0)
    local knob = mk("Frame", { Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(0,-7,0.5,-7),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 6 }, trackF)
    round(knob, 7)
    local db = mk("TextButton", { Size = UDim2.new(1,24,1,26), Position = UDim2.new(0,-12,0,-10),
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
    slider_conn_seq = slider_conn_seq + 1
    local cid = slider_conn_seq
    track("sliderBegin_"..cid, db.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = true; setX(i.Position.X) end
    end))
    track("sliderMove_"..cid, UIS.InputChanged:Connect(function(i)
        if dg and i.UserInputType == Enum.UserInputType.MouseMovement then setX(i.Position.X) end
    end))
    track("sliderEnd_"..cid, UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = false end
    end))
    return st
end
local function button(parent, label, color, cb, order, height)
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 38), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 10); stroke(b, C.border, 1, 0.3)
    if color then
        b.BackgroundColor3 = color; b.BackgroundTransparency = 0.85; b.TextColor3 = Color3.new(1,1,1)
        local g = mk("Frame", { Size = UDim2.new(1,0,1,0), BackgroundColor3 = color,
            BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 2 }, b)
        round(g, 10); grad(g, color, C.accent2, 0)
    end
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
local function badge(parent, text, color, order, height)
    local l = mk("TextLabel", { Size = UDim2.new(1,0,0,height or 26), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, Text = text, TextColor3 = color or C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(l, 8); stroke(l, color or C.cyan, 1, 0.5); pad(l, 4)
    return l
end
local function mkInput(parent, placeholder, init, cb, order, height)
    local wrap = mk("Frame", { Size = UDim2.new(1,0,0,height or 36), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(wrap, 10); stroke(wrap, C.border, 1, 0.3)
    local tb = mk("TextBox", { Size = UDim2.new(1,-18,1,0), Position = UDim2.new(0, 9, 0, 0),
        BackgroundTransparency = 1, Text = init or "", PlaceholderText = placeholder or "",
        PlaceholderColor3 = C.dim, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false, ZIndex = 4 }, wrap)
    local deb = 0
    tb:GetPropertyChangedSignal("Text"):Connect(function()
        deb = deb + 1
        local my = deb
        task.delay(0.2, function()
            if deb == my then spcall(cb, tb.Text) end
        end)
    end)
    return tb
end
local function cycleBtn(parent, label, options, initIdx, cb, order, height)
    local idx = initIdx or 1
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 34), BackgroundColor3 = C.card,
        BorderSizePixel = 0, Text = "", TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 9); stroke(b, C.border, 1, 0.3)
    local lbl = mk("TextLabel", { Size = UDim2.new(1,-24,1,0), Position = UDim2.new(0,12,0,0),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, b)
    mk("TextLabel", { Size = UDim2.new(0,24,1,0), Position = UDim2.new(1,-24,0,0),
        BackgroundTransparency = 1, Text = "▾", TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, b)
    local function render()
        lbl.Text = label .. ": " .. tostring(options[idx])
    end
    render()
    b.MouseButton1Click:Connect(function()
        idx = idx % #options + 1
        render()
        spcall(cb, options[idx], idx)
    end)
    return b, function() return options[idx], idx end, function(i) idx = i; render() end
end

-- ═══════════ ITEM LIST + LOCATION FILTER ═══════════
local ITEM_LIST_MAX = 200
local _itemListFrame = nil

local function itemPassesFilter(item)
    if S.ListFilter == "all" then
        -- pass
    elseif S.ListFilter == "not_taken" then
        if S.Progress[item.key] then return false end
    elseif S.ListFilter == "taken" then
        if not S.Progress[item.key] then return false end
    else
        if item.kind ~= S.ListFilter then return false end
    end
    if S.ListLocation ~= "all" then
        if item.location ~= S.ListLocation then return false end
    end
    if S.ListQuery and S.ListQuery ~= "" then
        local q = string.lower(S.ListQuery)
        if not string.find(string.lower(item.name), q, 1, true)
           and not string.find(string.lower(item.location or ""), q, 1, true) then
            return false
        end
    end
    return true
end

local function sortItems(list)
    local sort = S.ListSort
    table.sort(list, function(a, b)
        if sort == "dist_asc" then return a.dist < b.dist end
        if sort == "dist_desc" then return a.dist > b.dist end
        if sort == "name_asc" then return string.lower(a.name) < string.lower(b.name) end
        if sort == "name_desc" then return string.lower(a.name) > string.lower(b.name) end
        if sort == "kind" then
            if a.kind ~= b.kind then return a.kind < b.kind end
            return a.dist < b.dist
        end
        if sort == "loc" then
            if (a.location or "") ~= (b.location or "") then return (a.location or "") < (b.location or "") end
            return a.dist < b.dist
        end
        return a.dist < b.dist
    end)
end

refreshItemList = function()
    if not _itemListFrame then return end
    local parent = _itemListFrame
    for _, c in ipairs(parent:GetChildren()) do
        if c:IsA("Frame") or c:IsA("TextButton") or c:IsA("TextLabel") then
            pcall(function() c:Destroy() end)
        end
    end
    S._itemRows = {}

    local filtered = {}
    for _, item in ipairs(S.Items) do
        if itemPassesFilter(item) then table.insert(filtered, item) end
    end
    sortItems(filtered)

    local shown = 0
    for i, item in ipairs(filtered) do
        if shown >= ITEM_LIST_MAX then break end
        local taken = S.Progress[item.key] == true
        local ki = KIND_INFO[item.kind] or KIND_INFO.prompt

        local row = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundColor3 = C.card,
            BorderSizePixel = 0, LayoutOrder = i, ZIndex = 3 }, parent)
        round(row, 8); stroke(row, C.border, 1, 0.3)

        local icon = mk("TextLabel", { Size = UDim2.new(0, 22, 1, 0), Position = UDim2.new(0, 6, 0, 0),
            BackgroundTransparency = 1, Text = ki.icon, TextColor3 = ki.color,
            Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 4 }, row)

        local nm = mk("TextLabel", { Size = UDim2.new(0, 150, 0, 14), Position = UDim2.new(0, 30, 0, 3),
            BackgroundTransparency = 1, Text = item.name, TextColor3 = taken and C.green or C.text,
            Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, row)

        local loc = mk("TextLabel", { Size = UDim2.new(0, 150, 0, 12), Position = UDim2.new(0, 30, 0, 18),
            BackgroundTransparency = 1, Text = item.location or "?", TextColor3 = C.dim,
            Font = Enum.Font.GothamMedium, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, row)

        local dist = mk("TextLabel", { Size = UDim2.new(0, 50, 1, 0), Position = UDim2.new(0, 184, 0, 0),
            BackgroundTransparency = 1, Text = fmtDist(item.dist), TextColor3 = C.cyan,
            Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, row)

        local tpBtn = mk("TextButton", { Size = UDim2.new(0, 28, 0, 24), Position = UDim2.new(1, -64, 0.5, -12),
            BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "TP", TextColor3 = Color3.new(1,1,1),
            Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(tpBtn, 6)
        tpBtn.MouseButton1Click:Connect(function()
            if item.obj and item.obj.Parent then
                spcall(function()
                    tpTo(item.pos + Vector3.new(0, 3, 0))
                    sound(SFX.tp)
                end)
            end
        end)

        local markBtn = mk("TextButton", { Size = UDim2.new(0, 28, 0, 24), Position = UDim2.new(1, -34, 0.5, -12),
            BackgroundColor3 = taken and C.green or C.card2, BorderSizePixel = 0,
            Text = taken and "✓" or "○", TextColor3 = Color3.new(1,1,1),
            Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(markBtn, 6)
        markBtn.MouseButton1Click:Connect(function()
            if S.Progress[item.key] then
                S.Progress[item.key] = nil
                markBtn.Text = "○"; markBtn.BackgroundColor3 = C.card2
                nm.TextColor3 = C.text
            else
                S.Progress[item.key] = true
                markBtn.Text = "✓"; markBtn.BackgroundColor3 = C.green
                nm.TextColor3 = C.green
            end
            saveProg()
        end)

        S._itemRows[item.uid] = { nm = nm, markBtn = markBtn, tpBtn = tpBtn, row = row }
        shown = shown + 1
    end

    if shown == 0 then
        mk("TextLabel", { Size = UDim2.new(1,0,0,40), BackgroundTransparency = 1,
            Text = "Ничего не найдено по фильтру", TextColor3 = C.dim,
            Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center,
            LayoutOrder = 1, ZIndex = 3 }, parent)
    end
end

locDD = (function()
    local locations = {}
    local function refresh()
        locations = {}
        local set = {}
        for _, item in ipairs(S.Items) do
            if item.location and not set[item.location] then
                set[item.location] = true
                table.insert(locations, item.location)
            end
        end
        table.sort(locations)
        table.insert(locations, 1, "all")
    end
    return { Refresh = refresh, Get = function() return locations end }
end)()

-- ═══════════ TAB: FARM ═══════════
do
    local sf = tabFarm
    local order = 0
    local function nextOrder() order = order + 1; return order end

    section(sf, "Сканер", "🔍", nextOrder(), C.accent)
    local scanBtn = button(sf, "▶  СКАНИРОВАТЬ МИР", C.accent, function()
        if S.ScanRunning then return end
        S.ScanRunning = true; S.ScanComplete = false; S.ScanAbort = false
        showLoadOverlay()
        S.ScanThread = task.spawn(function()
            spcall(function()
                local found = scanAllProgressive(updateLoadProgress)
                S.ScanComplete = true
                if locDD then locDD.Refresh() end
                if refreshItemList then refreshItemList() end
                if S.ItemESP.on and refreshItemESP then refreshItemESP() end
                S._lastEventText = ("Скан: найдено %d"):format(found)
            end)
            S.ScanRunning = false
            hideLoadOverlay()
        end)
        _G.__KAISAR_V590._scanThread = S.ScanThread
    end, nextOrder(), 44)

    local scanRangeSlider = slider(sf, "Радиус сканирования", 1000, 5e8, S.ScanRange, function(v)
        S.ScanRange = v; saveCfg()
    end, nextOrder(), 0)

    local deepScanToggle = toggle(sf, "Глубокий скан (ключевые слова)", S.DeepScan, function(v)
        S.DeepScan = v; saveCfg()
    end, nextOrder())

    local espToggle = toggle(sf, "ESP предметов", S.ItemESP.on, function(v)
        if v then startItemESP() else stopItemESP() end
        saveCfg()
    end, nextOrder())

    section(sf, "Спавн", "🏠", nextOrder(), C.green)
    local spawnRow = mk("Frame", { Size = UDim2.new(1,0,0,38), BackgroundTransparency = 1,
        LayoutOrder = nextOrder(), ZIndex = 3 }, sf)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center }, spawnRow)

    local rememberBtn = mk("TextButton", { Size = UDim2.new(0.5, -4, 1, 0), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = "📍 Запомнить спавн", TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false, Active = true,
        LayoutOrder = 1, ZIndex = 3 }, spawnRow)
    round(rememberBtn, 10); stroke(rememberBtn, C.border, 1, 0.3)
    rememberBtn.MouseButton1Click:Connect(function()
        if rememberSpawn() then sound(SFX.ok); S._lastEventText = "Спавн запомнен" end
    end)

    local tpSpawnBtn = mk("TextButton", { Size = UDim2.new(0.5, -4, 1, 0), BackgroundColor3 = C.green,
        BorderSizePixel = 0, Text = "🏠 ТП на спавн (Q)", TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false, Active = true,
        LayoutOrder = 2, ZIndex = 3 }, spawnRow)
    round(tpSpawnBtn, 10)
    tpSpawnBtn.MouseButton1Click:Connect(function()
        spcall(doQTPSpawn)
    end)

    local tpModeCycle = cycleBtn(sf, "Режим ТП", {"instant", "run", "fly"}, 1, function(v)
        S.TPMode = v; saveCfg()
    end, nextOrder(), 34)

    section(sf, "Список предметов", "📋", nextOrder(), C.cyan)
    local filterInput = mkInput(sf, "Поиск по имени / локации...", S.ListQuery, function(v)
        S.ListQuery = v
        if refreshItemList then refreshItemList() end
    end, nextOrder(), 36)

    local filterCycle = cycleBtn(sf, "Фильтр", LIST_FILTER_ORDER, 1, function(v)
        S.ListFilter = v
        if refreshItemList then refreshItemList() end
        saveCfg()
    end, nextOrder(), 34)

    local sortCycle = cycleBtn(sf, "Сортировка", LIST_SORT_ORDER, 1, function(v)
        S.ListSort = v
        if refreshItemList then refreshItemList() end
        saveCfg()
    end, nextOrder(), 34)

    local listFrame = mk("Frame", { Size = UDim2.new(1,0,0,0), BackgroundTransparency = 1,
        LayoutOrder = nextOrder(), ZIndex = 2 }, sf)
    pcall(function() listFrame.AutomaticSize = Enum.AutomaticSize.Y end)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, listFrame)
    _itemListFrame = listFrame

    local refreshBtn = button(sf, "🔄 Обновить список", C.accent, function()
        if locDD then locDD.Refresh() end
        if refreshItemList then refreshItemList() end
    end, nextOrder(), 36)
end

-- ═══════════ TAB: ADMIN ═══════════
do
    local sf = tabAdmin
    local order = 0
    local function nextOrder() order = order + 1; return order end

    section(sf, "Персонаж", "🧍", nextOrder(), C.accent)
    local speedToggle = toggle(sf, "Speed Hack", S.Speed.on, function(v)
        setSpeed(v, S.Speed.val); saveCfg()
    end, nextOrder())
    local speedSlider = slider(sf, "Скорость", 16, 1000, S.Speed.val, function(v)
        S.Speed.val = v
        if S.Speed.on then setSpeed(true, v) end
    end, nextOrder(), 0)

    local jumpToggle = toggle(sf, "Jump Hack", S.Jump.on, function(v)
        setJump(v, S.Jump.val); saveCfg()
    end, nextOrder())
    local jumpSlider = slider(sf, "Прыжок", 50, 1000, S.Jump.val, function(v)
        S.Jump.val = v
        if S.Jump.on then setJump(true, v) end
    end, nextOrder(), 0)

    local godToggle = toggle(sf, "God Mode", S.God, function(v)
        S.God = v
        if v then startGod() else stopGod() end
        saveCfg()
    end, nextOrder())

    local flyToggle = toggle(sf, "Fly", S.Fly.on, function(v)
        if v then startFly() else stopFly() end
        saveCfg()
    end, nextOrder())
    local flySlider = slider(sf, "Скорость полёта", 10, 500, S.Fly.speed, function(v)
        S.Fly.speed = v
    end, nextOrder(), 0)

    local noclipToggle = toggle(sf, "Noclip", S.Noclip.on, function(v)
        if v then startNoclip() else stopNoclip() end
        saveCfg()
    end, nextOrder())

    local invisToggle = toggle(sf, "Invisible", S.Invisible.on, function(v)
        if v then startInvisible() else stopInvisible() end
        saveCfg()
    end, nextOrder())

    local scaleToggle = toggle(sf, "Изменить размер", S.CharScale.on, function(v)
        if v then startCharScale() else stopCharScale() end
        saveCfg()
    end, nextOrder())
    local scaleSlider = slider(sf, "Размер", 0.5, 3, S.CharScale.val, function(v)
        S.CharScale.val = v
        if S.CharScale.on then applyCharScale() end
    end, nextOrder(), 2)

    section(sf, "Бой", "⚔️", nextOrder(), C.red)
    local oneShotToggle = toggle(sf, "One Shot (урон оружием)", S.OneShot.on, function(v)
        if v then startOneShot() else stopOneShot() end
        saveCfg()
    end, nextOrder())

    local antiRagdollToggle = toggle(sf, "Anti-Ragdoll", S.AntiRagdoll.on, function(v)
        if v then startAntiRagdoll() else stopAntiRagdoll() end
        saveCfg()
    end, nextOrder())

    local antiVoidToggle = toggle(sf, "Anti-Void", S.AntiVoid.on, function(v)
        if v then startAntiVoid() else stopAntiVoid() end
        saveCfg()
    end, nextOrder())

    section(sf, "Мир и камера", "🌍", nextOrder(), C.cyan)
    local fullbrightToggle = toggle(sf, "Fullbright", S.Fullbright.on, function(v)
        if v then startFullbright() else stopFullbright() end
        saveCfg()
    end, nextOrder())

    local espPlayersToggle = toggle(sf, "ESP игроков", S.ESPPlayers.on, function(v)
        if v then startPlayerESP() else stopPlayerESP() end
        saveCfg()
    end, nextOrder())

    local clickTPToggle = toggle(sf, "ClickTP (ЛКМ)", S.ClickTP.on, function(v)
        if v then startClickTP() else stopClickTP() end
        saveCfg()
    end, nextOrder())

    local freecamBtn = button(sf, "🎥 Freecam (вкл/выкл)", C.accent, function()
        if S.Freecam.on then stopFreecam() else startFreecam() end
    end, nextOrder(), 36)

    section(sf, "Служебное", "⚙️", nextOrder(), C.gold)
    local afkToggle = toggle(sf, "AFK (анти-кик)", S.AFK, function(v)
        if v then startAFK() else stopAFK() end
        saveCfg()
    end, nextOrder())

    local clearProgBtn = button(sf, "🗑 Очистить прогресс", C.red, function()
        clearProg()
        if refreshItemList then refreshItemList() end
        S._lastEventText = "Прогресс очищен"
    end, nextOrder(), 36)
end

-- ═══════════ TAB: AUTOFARM ═══════════
do
    local sf = tabAuto
    local order = 0
    local function nextOrder() order = order + 1; return order end

    section(sf, "Автофарм", "🤖", nextOrder(), C.green)
    local afToggle = toggle(sf, "Включить автофарм", S.AutoFarm.on, function(v)
        if v then startAutoFarm() else stopAutoFarm() end
        saveCfg()
    end, nextOrder())

    local modeCycle = cycleBtn(sf, "Режим сбора", {"all", "fruit", "egg", "prompt", "click", "tool", "touch"}, 1, function(v)
        S.AutoFarm.mode = v; saveCfg()
    end, nextOrder(), 34)

    local delaySlider = slider(sf, "Задержка между целями (сек)", 0.05, 2.0, S.AutoFarm.delay, function(v)
        S.AutoFarm.delay = v; saveCfg()
    end, nextOrder(), 2)

    local statsBadge = badge(sf, "Готов к запуску", C.cyan, nextOrder(), 28)

    local statusTask = task.spawn(function()
        while gui and gui.Parent do
            task.wait(0.5)
            if S.AutoFarm.on then
                local total, taken, failed = autoFarmStats()
                spcall(function()
                    if statsBadge and statsBadge.Parent then
                        statsBadge.Text = ("Собрано %d / %d  (✗%d)"):format(taken, total, failed)
                    end
                end)
            else
                spcall(function()
                    if statsBadge and statsBadge.Parent then
                        statsBadge.Text = ("Сессия: %d  |  Всего: %d"):format(S.SessionTaken, S.Total)
                    end
                end)
            end
        end
    end)

    section(sf, "Ручное управление", "✋", nextOrder(), C.cyan)
    local collectNearestBtn = button(sf, "🎯 Собрать ближайший", C.accent, function()
        local myChar = LP.Character; if not myChar then return end
        local hrp = myChar:FindFirstChild("HumanoidRootPart"); if not hrp then return end
        local myPos = hrp.Position
        local best, bestDist = nil, math.huge
        for _, item in ipairs(S.Items) do
            if item.obj and item.obj.Parent and not S.Progress[item.key] and item.kind ~= "location" then
                local d = (item.pos - myPos).Magnitude
                if d < bestDist then best = item; bestDist = d end
            end
        end
        if best then
            local okG, why = stealOne(best, nil, nil)
            S._lastEventText = okG and ("✓ " .. best.name) or ("✗ " .. best.name .. " (" .. tostring(why) .. ")")
        else
            S._lastEventText = "Нет доступных целей"
        end
    end, nextOrder(), 36)

    local rescanBtn = button(sf, "🔄 Пересканировать и собрать всё", C.green, function()
        if S.ScanRunning then return end
        S.ScanRunning = true; S.ScanAbort = false
        showLoadOverlay()
        S.ScanThread = task.spawn(function()
            spcall(function()
                scanAllProgressive(updateLoadProgress)
                if locDD then locDD.Refresh() end
                if refreshItemList then refreshItemList() end
                S._lastEventText = "Скан завершён"
            end)
            S.ScanRunning = false
            hideLoadOverlay()
        end)
    end, nextOrder(), 36)
end

-- ═══════════ TAB: KEYS ═══════════
do
    local sf = tabKeys
    local order = 0
    local function nextOrder() order = order + 1; return order end

    section(sf, "Хоткеи", "⌨️", nextOrder(), C.accent)

    local qtpToggle = toggle(sf, "Q — ТП на спавн (мгновенно)", S.Hotkeys.QTPSpawn, function(v)
        S.Hotkeys.QTPSpawn = v; saveCfg()
    end, nextOrder())

    local qtpSlider = slider(sf, "Задержка Q-ТП (сек)", 0.1, 3.0, S.Hotkeys.QTPSpawnCooldown, function(v)
        S.Hotkeys.QTPSpawnCooldown = v; saveCfg()
    end, nextOrder(), 2)

    local qtpInfo = badge(sf, "Нажми Q в игре — телепорт на спавн", C.cyan, nextOrder(), 28)

    section(sf, "Прочее", "📌", nextOrder(), C.gold)
    local helpBadge = badge(sf, "Q — спавн  |  ЛКМ — ClickTP (если вкл)", C.text2, nextOrder(), 28)
    local versionBadge = badge(sf, "Kaisar Lite v59.1 · SOLARA-friendly", C.dim, nextOrder(), 28)
end

-- ═══════════ INIT ═══════════
switchTab(S.ActiveTab or "farm")
if S.Minimized then setMinimized(true) end

if S.ItemESP.on then startItemESP() end
if S.ESPPlayers.on then startPlayerESP() end
if S.God then startGod() end
if S.Speed.on then setSpeed(true, S.Speed.val) end
if S.Jump.on then setJump(true, S.Jump.val) end
if S.Fly.on then startFly() end
if S.Noclip.on then startNoclip() end
if S.Invisible.on then startInvisible() end
if S.Fullbright.on then startFullbright() end
if S.ClickTP.on then startClickTP() end
if S.AntiVoid.on then startAntiVoid() end
if S.AntiRagdoll.on then startAntiRagdoll() end
if S.CharScale.on then startCharScale() end
if S.OneShot.on then startOneShot() end
if S.AFK then startAFK() end

print(PRINT_PREFIX .. " v59.1 loaded · Q-TP ready · bugfixes applied")

end)

if not ok then
    warn(PRINT_PREFIX .. " FATAL: " .. tostring(err))
end
